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
  was drawn, applies fog, tone maps and grades, and writes the backbuffer.

There is deliberately **no deferred and no composite pass**. Lighting is done
where the geometry is, so there is no normal buffer, no material buffer, and no
full-resolution read/write pair beyond the single `colortex0` that Iris already
gives every pack. On a Radeon 680M the bottleneck is memory bandwidth, and an
extra RGBA8 buffer costs about 16 MiB of traffic per pass at 1080p.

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
  and by sky exposure so caves are not lit through the ground.

Sky exposure comes from the lightmap *coordinate*, not the lightmap *colour*.
Iris maps light level `L` to the coordinate `(L * 16 + 8) / 256`, so
`lib/lightmap.glsl` inverts that to recover a time-of-day independent 0..1
value. Using the coordinate rather than the sampled colour is what lets the
pack apply its own day/night brightness instead of vanilla's.

Geometry whose normals cannot be trusted — the hand and lit particles — uses
`shadeLightmapped` instead, which uses the vanilla lightmap colour directly.
The hand is drawn with its own modelview matrix, so a directional term would
point in the wrong direction.

## Sky

The sky is analytic. `gbuffers_skybasic` and `gbuffers_skytextured` discard
everything, which suppresses vanilla's sky dome, stars, sun and moon textures.
`final` then paints any pixel whose depth is still 1.0. That means the sky is
computed once per visible pixel instead of being overdrawn, and the sun and
moon are circles rather than 16×16 textures.

In the Nether and End the backdrop is a flat fog colour instead, because there
is no sun to light anything and no sky to draw. `lib/celestial.glsl` treats any
dimension that is not Nether or End as the overworld, so a custom dimension
still gets a sky.

## Dimensions

`DIMENSION_NETHER` and `DIMENSION_END` disable direct sunlight and switch the
ambient and backdrop colours. The End keeps a bright ambient because its sky
light level is 15 everywhere; the Nether is dark and relies on block light.

## What is not here yet

- No screen-space ambient occlusion, reflections, or bloom.
- No volumetric light shafts, cloud shadows, or PBR material channels.
- No temporal anything. Every frame is independent, which keeps it cheap and
  means there is no ghosting to debug.
