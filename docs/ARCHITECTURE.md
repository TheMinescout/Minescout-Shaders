# Architecture

## Pipeline

```
shadow  ->  gbuffers_*  ->  final
```

Three stages, two of them per-pixel passes over the whole frame:

- **shadow** renders the world from the sun or moon into one depth-only
  shadow map. No colour attachment is written, so nothing is allocated for it.
- **gbuffers_\*** render every piece of world geometry, forward-shaded. Each
  program samples the lightmap, the shadow map, and writes a finished colour
  into `colortex0`.
- **final** reads `colortex0` and `depthtex0`, generates the sky where nothing
  was drawn, applies fog, optionally applies depth-only AO, FXAA and bloom, then
  tone maps and grades, and writes the backbuffer.

There is deliberately **no deferred and no composite pass**. Lighting is done
where the geometry is, so there is no normal buffer, no material buffer, and no
full-resolution read/write pair beyond the single `colortex0` that Iris already
gives every pack. On a Radeon 680M the bottleneck is memory bandwidth, and an
extra RGBA8 buffer costs about 16 MiB of traffic per pass at 1080p.

## Settings and tiers

Every user option is declared once in `shaders/lib/settings.glsl`. Iris requires
an option macro to be defined identically in every file that reads it, so no
other file declares one. `shaders/shaders.properties` only says which options
appear on which screen and what each profile sets.

The five profiles are **Potato**, **Low**, **Medium**, **High** and **Ultra**.
The shipped defaults in `settings.glsl` are exactly Low, so the pack starts on
the Radeon 680M profile. The profiles are complete: each one sets every option,
which `tools/validate.py` enforces so a preset cannot silently inherit a value
from another tier.

Cost is controlled in three ways:

- **Compile-time gating.** `SHADOWS_ENABLED`, `AO_QUALITY`, `BLOOM_QUALITY`,
  `SKY_QUALITY`, `FXAA`, `WATER_WAVES`, `WATER_SPECULAR`, `WATER_FOAM`,
  `CLOUD_SHADING`, `STARS`, `VIGNETTE` and `DITHER` all remove code when off.
  Potato therefore does not pay for a branch it never takes.
- **Sampler removal.** `lib/shadow.glsl` declares `shadowtex0` only inside
  `#ifdef SHADOWS_ENABLED`. When Potato has no shadow sampler, Iris does not
  allocate the shadow targets and skips the shadow pass entirely.
- **Runtime uniform branches.** Float options such as `WATER_REFLECTION` use a
  uniform branch so `0.0` skips the sky lookup at runtime while keeping the
  shader compact.

`tools/validate.py` compiles the shipped defaults, all five profiles, both
boolean extremes, every boolean flipped on its own, and every value of every
integer enum across the Overworld, Nether and End trees. It also checks that
every declared option is exposed on a settings screen and read by at least one
shader, so an option that does nothing fails `make check`.

## Buffers

| Buffer | Format | Written by | Read by |
| --- | --- | --- | --- |
| `colortex0` | RGBA8 | every gbuffers program | `final` |
| `depthtex0` | depth | automatic | `final` |
| `depthtex1` | depth, opaque only | automatic | `gbuffers_water` |
| `shadowtex0` | depth | `shadow` | every lit program |

`depthtex1` is what gives water its thickness: the distance between the opaque
surface behind the water and the water surface itself is how much water the
light had to cross.

The optional AO, FXAA and bloom effects reuse `depthtex0` and `colortex0`
inside `final`. They add no buffer, which is why they are affordable enough to
ship behind toggles rather than as a separate deferred architecture.

## Library order

`shaders/lib/` is included by every program. The order matters:

```
settings   options and constants; every option in the pack lives here
uniforms   non-sampler uniforms only
varyings   shared out/in list, switched by the MC_VSH macro
vertex     shared vertex setup
common     math helpers
space      view / player / shadow space conversions
celestial  sun, moon and ambient colour
shadow     shadow map sampling
lightmap   light level decoding
lighting   the shading model
sky        analytic sky
fog        atmospheric fog
water      water shading
tonemap    tone mapping and grading
```

Each library declares the samplers it needs and nothing else, so no program
ever declares a sampler for a buffer it is writing into. `shadow.fsh` does not
include `shadow.glsl`, for example, because sampling the shadow map while
rendering it is undefined.

## Lighting model

`shadeSurface` combines three terms:

- **Ambient** — `ambientLightColor()` scaled by sky exposure from the lightmap.
- **Block light** — warm, from the block-light half of the lightmap.
- **Direct** — sun or moon colour, attenuated by the shadow map, by `N·L`,
  and by sky exposure so caves are not lit through the ground. When
  `SHADOWS_ENABLED` is off the shadow term is simply 1.0 and the shadow pass is
  not built. `SHADOW_STRENGTH` mixes the shadow term toward fully lit, so the
  user can soften shadows without changing the tap count.

Sky exposure comes from the lightmap *coordinate*, not the lightmap *colour*.
Iris maps light level `L` to the coordinate `(L * 16 + 8) / 256`, so
`lib/lightmap.glsl` inverts that to recover a time-of-day independent 0..1
value. Using the coordinate rather than the sampled colour is what lets the
pack apply its own day/night brightness instead of vanilla's.

Geometry whose normals cannot be trusted — the hand and lit particles — uses
`shadeLightmapped` instead, which uses the vanilla lightmap colour directly.
The hand is drawn with its own modelview matrix, so a directional term would
point in the wrong direction. Clouds use `shadeClouds` when `CLOUD_SHADING` is
on: the same sun direction as terrain, plus a little lightmap fill, but no
shadow lookup because vanilla cloud geometry sits outside the shadow volume.

## Sky

The sky is analytic. `gbuffers_skybasic` and `gbuffers_skytextured` discard
everything, which suppresses vanilla's sky dome, stars, sun and moon textures.
`final` then paints any pixel whose depth is still 1.0. That means the sky is
computed once per visible pixel instead of being overdrawn, and the sun and
moon are circles rather than 16×16 textures.

`SKY_QUALITY` controls how much of that is built. Quality 1 keeps only the
zenith-to-horizon gradient; quality 2 adds the sun disc and sunset tint;
quality 3 adds the moon disc and the sun halo scaled by `SKY_GLOW`. `STARS`
adds the star field independently, so it can be disabled on its own.

In the Nether and End the backdrop is a flat fog colour instead, because there
is no sun to light anything and no sky to draw. `lib/celestial.glsl` treats any
dimension that is not Nether or End as the overworld, so a custom dimension
still gets a sky.

## Water

Water is forward-shaded in `gbuffers_water`. `lib/water.glsl` builds a wave
normal from three directional sine waves, fades each wave once its wavelength
falls below the pixel footprint, and scales the animation by
`WATER_WAVE_SPEED`. The sky reflection is a single `backdrop()` lookup, skipped
at runtime when `WATER_REFLECTION` is 0. `WATER_SPECULAR` adds the sun or moon
glint, and `WATER_FOAM` adds a shallow-water band from the `depthtex1`
thickness. Absorption uses that same thickness, so deep water darkens and
greens with depth.

## Post effects

`final` can apply three optional effects without a second buffer:

- **AO** samples `depthtex0` in a small ring. A sample counts when it sits
  behind the current surface, within a world-space radius. `AO_QUALITY` sets 6
  or 12 samples; `AO_STRENGTH` scales the darkening. There is no normal buffer,
  so the effect is deliberately subtle.
- **FXAA** evaluates the composed scene at five luma taps, finds the edge
  direction, and blends two colour taps along it. It runs after sky and fog so
  the analytic sky is included.
- **Bloom** thresholds `colortex0`, sums a ring of eight taps, and optionally a
  second wider ring, then adds the result before tone mapping.

All three are compiled out when their quality option is 0 or their toggle is
off, so Potato and Low do not pay for them.

## Dimensions

`MINESCOUT_NETHER` and `MINESCOUT_END` disable direct sunlight and switch the
ambient and backdrop colours. Because Iris defines no `DIMENSION_*` macro, the
only way to set them is a mirrored program tree in `shaders/world-1/` and
`shaders/world1/`, generated by `tools/sync_dimensions.py`.

Neither dimension reports sky light, so `shadeSurface()` uses a flat ambient
there instead of scaling by the lightmap: `lm.y` is 0 in the Nether, and
scaling by it would leave nothing but `MIN_LIGHT`. The End keeps a brighter
ambient because end stone is pale and the void around it is black.
`NETHER_BRIGHTNESS` and `END_BRIGHTNESS` multiply those flat ambients so each
dimension can be tuned without touching the shader.

## What is not here yet

- No screen-space reflections, volumetric light shafts, cloud shadows, or PBR
  material channels.
- No normal buffer, so AO is depth-only and FXAA works on colour edges rather
  than material edges.
- No cascaded shadow maps. One map covers the whole shadow distance.
- No temporal anything. Every frame is independent, which keeps it cheap and
  means there is no ghosting to debug.
