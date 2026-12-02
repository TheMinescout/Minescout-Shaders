# Minescout Shaders — in-game test report

The first real run of this pack in Minecraft. It found four defects and one
non-defect; **all four are fixed in this tree**, and the fixes are the ones
verified in game. A second run, after the dimension and water work, found a
fifth defect in the way Iris handles per-dimension folders; that is fixed too
and is the reason the dimension trees are now generated to full size.

Images marked *before* were captured with the pack as it was before those fixes,
*after* with the patched build.

| | |
|---|---|
| Minecraft | 26.3 (Fabric 0.20.1, Java 25.0.1) |
| Shader loader | Iris 1.11.7+mc26.3 |
| Performance mod | Sodium 0.9.2+mc26.3 |
| Graphics device | `llvmpipe (LLVM 19.1.7, 256 bits) (Mesa)` — **software rendering**, OpenGL 4.5 Core Profile, Mesa 25.0.7-2+deb13u1 |
| Window | 854×480, vsync off |
| World | singleplayer, render distance 8, simulation distance 8 |

<img src="tests/overview.jpg" width="780" alt="Forest canopy seen from above, with the pack's water reflections">

> **About the hardware.** Every frame took about a second on the software
> rasteriser, so the frame rates observed here say nothing about a Radeon 680M.
> What does carry over is correctness: same pack, same Iris pipeline, same GLSL
> compiler, same driver stack. Performance has to be measured on the real GPU.

## Status

| Area | Before | Now |
|---|---|---|
| Pack loads on 26.3 | fails, shaders disabled | loads, four pipelines, no shader errors |
| Sky, fog, atmosphere | OK | OK |
| Sun, moon, stars | OK | OK |
| Shadows | OK | OK |
| Water | black side faces, banding | side faces match vanilla, banding gone at grazing angles |
| Nether sky | overworld blue | correct teal void |
| Nether terrain | lit as if in daylight | flat warm ambient, lava glow, no sun |
| End sky | overworld blue | correct flat void |
| End terrain | lit as if in daylight | flat violet ambient, no sun |
| Underwater | OK | OK |
| Torch light | OK | OK |
| FPS | not measurable on llvmpipe | still not measurable here |

---

## Defect 1 — the pack did not load at all

With the pack as it was, Iris gave up and turned shaders off:

```
[Render thread/INFO]: OpenGL debug message: id=1, source=SHADER COMPILER, type=ERROR,
    severity=HIGH, message='0:1(10): error: the compatibility profile is not supported'
[Render thread/WARN]: Shader compilation log for lines: 0:1(10): error: the compatibility profile is not supported
[Render thread/ERROR]: Failed to create shader rendering pipeline, disabling shaders!
net.irisshaders.iris.gl.shader.ShaderCompileException: lines: lines: 0:1(10): error: the compatibility profile is not supported
    at knot//net.irisshaders.iris.pipeline.programs.ShaderCreator.createShader(ShaderCreator.java:239)
```

The failure was confined to `shaders/gbuffers_line.vsh` and
`shaders/gbuffers_line.fsh`. Repacking the identical pack without those two
files loaded cleanly: four pipelines created, zero shader errors.

**Why.** Every program declares `#version 330 compatibility`. Iris normally
rewrites that line and injects replacements for the legacy builtins, which is
why the other files compiled. The `lines` program is special: Iris wraps the
pack's `main()` in a generated core-profile wrapper that draws each line twice
with an NDC offset to widen it (`iris_widen_lines` in `VanillaTransformer`).
That wrapper is core GLSL, so the `compatibility` qualifier on the pack's line
shader was rejected before the rest of the file was looked at. Changing only
that file to `#version 330 core` failed next on
`no function with name 'ftransform'`, because `ftransform` and `gl_Vertex` are
only injected on the vanilla-fallback path, never for programs the pack supplies.

**Fix.** `gbuffers_line` is deleted and Iris's internal line renderer is used
instead. It draws the same vertex-coloured lines the pack's program did, so
nothing is lost: the block outline and debug lines render normally and the log
is free of shader errors.

---

## Defect 2 — Nether and End rendered the overworld sky

The Nether showed the overworld blue gradient through gaps in the ceiling:

<img src="tests/nether-before.jpg" width="780" alt="Nether with the overworld sky leaking through the ceiling">

`shaders/lib/celestial.glsl` gated the whole otherworld path on:

```glsl
#if defined(DIMENSION_NETHER) || defined(DIMENSION_END)
    #define MINESCOUT_OTHERWORLD 1
#endif
```

**Why.** Those macros are not defined by Iris 1.11.7 on MC 26.3. Verified three
ways: a probe shader that colours the sky per branch rendered the "no macro
defined" colour in the Nether; no `DIMENSION` string exists anywhere inside
`iris-fabric-1.11.7+mc26.3.jar`; and `IrisDefines`/`StandardMacros` only emit
`BIOME_*`, `CAT_*`, `PPT_*`, `MC_VERSION`, `MC_GLSL_VERSION`, `IS_IRIS` and the
DH/CT flags. So `MINESCOUT_OTHERWORLD` was never defined: `backdrop()` fell
through to `skyRadiance()`, and the light functions took the overworld branch in
every dimension.

**Fix.** Iris still honours per-dimension program folders, so the Nether and the
End get their own `final` program:

```
shaders/world-1/final.fsh     Nether
shaders/world1/final.fsh      End
```

Each is a copy of `final.fsh` with `#define MINESCOUT_OTHERWORLD 1` after the
`#version` line. The Nether void now comes from `fogColor`, which is correct:
vanilla MC 26.3's Nether fog is **teal**, not red —

<img src="tests/nether-vanilla.jpg" width="780" alt="Vanilla Nether with shaders off, showing the teal fog">

sampled with shaders off, the void is `srgb(11,49,47)`. The patched pack
produces the same teal:

<img src="tests/nether-after.jpg" width="780" alt="Nether after the fix, with the correct teal void">

**Caveat.** This fix only made the sky right, and that made the folder look
harmless: the sky changed, nothing else visibly did. In fact a dimension folder
replaces the whole pipeline for that dimension (see defect 5), and
`MINESCOUT_OTHERWORLD` also drives lighting, so the Nether kept rendering as if
it were in daylight until the trees were mirrored in full.

---

## Defect 3 — water side faces rendered black

Standing outside a 50×40×8 block of water, the side faces rendered
`srgb(1,5,7)` against vanilla's `srgb(31,60,57)` — effectively black. The top
surface was fine.

<img src="tests/water-before.jpg" width="780" alt="Water with black side faces and banding on the surface">

**Why.** `shaders/lib/water.glsl` estimates how much water the view ray crosses:

```glsl
float thickness = max(linearDepth(bottomDepth) - linearDepth(gl_FragCoord.z), 0.0);
vec3 absorb = exp(-thickness * vec3(0.45, 0.22, 0.16) * WATER_ABSORPTION);
```

On a side face the ray crosses the whole body, so `thickness` was tens of blocks
and `absorb` collapsed to zero, leaving only a weak fresnel reflection. That
would have been fine if the absorption only applied to top faces — but with
`WATER_WAVES` enabled, `normal` comes from `waveNormal()`, which always returns
a **Y-up** normal. Every face therefore looked like a top face, and a fix keyed
off `normal.y` changed nothing.

**Fix.** The thickness is keyed off the **geometric** normal, and the absorption
is floored:

```glsl
vec3 geomNormal = normalize(mat3(gbufferModelViewInverse) * normalView);
float topness = smoothstep(0.55, 0.95, geomNormal.y);
float thickness = mix(1.5, max(linearDepth(bottomDepth) - linearDepth(gl_FragCoord.z), 0.0), topness);
...
vec3 absorb = max(exp(-thickness * vec3(0.45, 0.22, 0.16) * WATER_ABSORPTION), vec3(0.10));
```

Side faces go from `srgb(1,5,7)` to `srgb(33,63,57)`, visually identical to
vanilla's `srgb(31,60,57)`:

<img src="tests/water-after.jpg" width="780" alt="Water after the fix, with teal side faces matching vanilla">

---

## Defect 4 — banding and moiré on the water surface

At grazing angles the top surface showed hard horizontal stripes. `waveNormal()`
sums three sines up to 3.1 rad/block with no distance LOD, so the normal aliased
as soon as a pixel covered more than a fraction of a wavelength:

<img src="tests/water-reflection.jpg" width="780" alt="Water reflecting the sky, with visible banding across the surface">

**Fix.** Each wave now fades out once its wavelength drops below the pixel
footprint, which is the regime where it can only alias:

```glsl
grad *= WATER_WAVE_HEIGHT * exp(-length(worldPos - cameraPosition) * 0.03);
```

Re-run in game on a 12x320 water strip viewed down its length: the surface is
smooth, with a faint ripple pattern converging to the horizon and no stripes.

<img src="tests/water-grazing.jpg" width="780" alt="Long water strip seen along its length; no banding">


---

## Defect 5 — a dimension folder replaces the whole pipeline

The first round fixed the Nether and End sky by overriding `final.fsh` in
`shaders/world-1/` and `shaders/world1/`. Rebuilding the dimension lighting on
top of that looked correct in review, and both dimensions still reported a
healthy pipeline, but in game the Nether rendered as empty teal fog with a few
particles and **no terrain at all**:

<img src="tests/pipeline-loses-terrain.jpg" width="780" alt="Nether with a world-1 folder: sky and particles only, no terrain">

With shaders off the same viewpoint shows netherrack, so the world and the
camera were fine — the pack was dropping every gbuffers pass.

Bisect, each step a pack built from the same tree:

| Pack | `world-1/` contents | Nether terrain |
|---|---|---|
| A | `final.fsh` only | missing |
| B | folder deleted | rendered |
| C | `final.vsh` + `final.fsh` | missing |

So it is not the missing vertex stage (that only earns a warning). A dimension
folder is not a set of patches over the base pack: for that dimension Iris
builds the pipeline from the folder alone, and every program not in the folder
simply does not run.

**Fix.** `world-1/` and `world1/` now mirror every root program with both
stages — 34 files each, `MINESCOUT_NETHER` or `MINESCOUT_END` at the top — and
`tools/sync_dimensions.py` generates them so they cannot drift. `make check`
compiles all three trees and `check_pairs()` fails a tree with an unmatched
stage, which is exactly the shape of this bug; before this change the validator
only looked at the root directory and would never have seen it.

With the mirrors in place the Nether renders again. Its ambient was still wrong
in a second way: `shadeSurface()` multiplied ambient by the sky light level, and
the Nether reports none, so only `MIN_LIGHT` survived and everything outside
lava light was nearly black (mean luminance 15.8 against vanilla's 25.3). The
ambient term is now flat in the other two dimensions:

```glsl
#ifdef MINESCOUT_OTHERWORLD
    // Neither the Nether nor the End has skylight, so lm.y is always 0.
    vec3 ambient = ambientLightColor() * AMBIENT_STRENGTH * ao + vec3(MIN_LIGHT);
#else
    vec3 ambient = ambientLightColor() * (lm.y * AMBIENT_STRENGTH) * ao + vec3(MIN_LIGHT);
#endif
```

After tuning against a shaders-off capture of the same viewpoint, the Nether
sits at mean luminance 24.8 against vanilla's 25.3, and the End at 24.6 against
26.8. Both keep a colour cast on purpose — warm for the Nether, violet for the
End — where vanilla neutralises the Nether with much heavier teal fog.

| Nether, pack | Nether, shaders off |
|---|---|
| <img src="tests/nether-terrain.jpg" alt="Nether with the pack: netherrack, lava glow, warped ceiling"> | <img src="tests/nether-terrain-vanilla.jpg" alt="Same viewpoint with shaders off"> |

| End, pack | End, shaders off |
|---|---|
| <img src="tests/end-terrain.jpg" alt="End island with the pack: end stone under a violet ambient"> | <img src="tests/end-terrain-vanilla.jpg" alt="Same viewpoint with shaders off"> |

The overworld is unaffected: the added branches are compiled out of its tree.

<img src="tests/overworld-noon.jpg" width="780" alt="Overworld at noon with the final pack">

---

## Not a defect — the square moon

With shaders off, MC 26.3 draws the sun and moon as opaque quads from
`textures/atlas/celestials.png-atlas`, so the moon appears as a grey square. The
pack's `gbuffers_skytextured` discards that quad and `final.fsh` draws an
analytic sun and moon disc instead, which renders correctly:

<img src="tests/night-sky.jpg" width="780" alt="Night sky with stars and the analytic moon">

The square is vanilla behaviour, not a pack bug.

---

## What works

### Sky and atmosphere

Clear gradient, horizon haze and a proper sun disc at noon:

<img src="tests/sun-noon.jpg" width="780" alt="Noon sky with the analytic sun disc">

Sunrise reddens the horizon and thickens the haze as expected:

<img src="tests/sunrise.jpg" width="780" alt="Sunrise with a reddened horizon and thicker haze">

### Shaders on versus off

Same viewpoint, same time of day. The pack adds the gradient, the haze and the
contrast; vanilla is flat.

| Shaders on | Shaders off |
|---|---|
| <img src="tests/shaders-on.jpg" width="370" alt="Shaders on"> | <img src="tests/shaders-off.jpg" width="370" alt="Shaders off"> |

### Shadows

A stone pillar on a flat platform at mid-morning casts a soft-edged shadow in
the correct direction, with the lit and shaded faces clearly separated:

<img src="tests/shadows.jpg" width="780" alt="Pillar casting a soft shadow on a stone platform">

### The End

Obsidian pillars, end stone and an End crystal beam, with the Ender Dragon's cast
shadow on the ground:

<img src="tests/end-dimension.jpg" width="780" alt="The End with pillars, crystal beam and the dragon's shadow">

### Underwater

Absorption tints the view teal and light shafts come through the surface:

<img src="tests/underwater.jpg" width="780" alt="Underwater view with absorption and light shafts">

### Torch light

Warm falloff around a single torch at night, against cool moonlight outside the
lit radius:

<img src="tests/torch-light.jpg" width="780" alt="Torch light falling off at night">

---

## Reproducing this test

- launch options: `-Xmx3G -Xms1G`, Fabric loader 0.20.1, `--username TestPlayer`
- `config/iris.properties`: `enableShaders=true`, `colorSpace=SRGB`,
  `maxShadowRenderDistance=32`
- video options: vsync off, render distance 8, simulation distance 8
- the run was driven from the in-game chat: `/gamemode spectator`, `/time set`,
  `/tp`, `/fill`, `/setblock`, `/execute in <dimension> run tp`
- Iris keybinds used: `K` toggles shaders, `I` opens the pack list, `R` reloads

`make check` and `make pack` are the gates before committing; CI runs both
(`.github/workflows/validate.yml`). `make check` compiles the root programs and
both dimension trees (1802 stages over the shipped defaults, five profiles,
boolean extremes, every boolean flip, and every integer enum value), runs the
unit tests, and `tools/sync_dimensions.py --check` fails if the dimension trees
are stale.

To iterate on a pack without restarting the game: replace the zip in
`shaderpacks/` and switch packs in the shader pack screen. Applying the *same*
pack name again does not re-read the file — switch to another pack and back, or
press `K` twice, otherwise the old pipeline keeps running and the comparison is
worthless.

## Issue #7: tier ladder and hardware investigation

The Potato/Low/Medium/High/Ultra ladder, the 38-option settings screen, and the
optional AO, FXAA, bloom, foam, cloud shading, and sky-quality paths are
validated offline in this tree. `make check` compiles 1802 stage/variant
combinations and the unit tests verify the profile matrix, option exposure and
usage, the dimension mirrors, and the committed archive.

They have **not** been run in a live client in this container. The environment
has no hardware GPU: `tools/gpu_report.py` reports no `/dev/dri`, no PCI display
adapter, no GLX renderer, and no Vulkan renderer. The earlier runs in this
document used llvmpipe, so they prove correctness only.

`docs/BENCHMARKING.md` records the limitation and gives the reproducible
MangoHud procedure for a Radeon 680M, plus `tools/benchmark.py` for average FPS,
frame time, and 1% / 0.1% lows. No frame-rate claim in this branch is a measured
GPU result.

## Still to check on real hardware

- frame time and FPS on a Radeon 680M at 1080p — llvmpipe cannot answer this
- the five presets in the Overworld, Nether, and End at render distance 8 and 12
- shadow map resolution and filter-quality presets under real load
- water reflection quality at a distance (reflections are analytic, not SSR)
- AO halos, FXAA edge quality, and bloom threshold on real content
- whether a later Iris build restores `DIMENSION_*`; if it does, the `world-1`
  and `world1` folders can be dropped again
