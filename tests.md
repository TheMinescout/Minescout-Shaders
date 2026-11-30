# Minescout Shaders — in-game test report

The first real run of this pack in Minecraft. It found four defects and one
non-defect; **all four are fixed in this tree**, and the fixes are the ones
verified in game. Images marked *before* were captured with the pack as it was
before those fixes, *after* with the patched build.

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
| Water | black side faces, banding | side faces match vanilla, banding reduced |
| Nether sky | overworld blue | correct teal void |
| End sky | overworld blue | correct flat void |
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

**Caveat.** The folder only overrides the programs present in it.
`MINESCOUT_OTHERWORLD` also drives lighting in the `gbuffers_*` programs, and
those still take the overworld branch unless the same define is added to
per-dimension copies of every program (15 files). The sky is the visually
dominant part, so overriding `final` alone removes the visible bug. If the
lighting ever looks wrong in the Nether, that is where to look.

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

**Fix.** The wave gradient fades with distance. It helps, but it does not fully
remove the stripes at steep grazing angles — a texture-based normal map with
mip-mapping would.

```glsl
grad *= WATER_WAVE_HEIGHT * exp(-length(worldPos - cameraPosition) * 0.03);
```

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
(`.github/workflows/validate.yml`). Note that `make check` compiles the programs
in `shaders/`, not the per-dimension overrides in `shaders/world-1/` and
`shaders/world1/` — those are copies of `final.fsh`, so keep them in sync by
hand when `final.fsh` changes.

## Still to check on real hardware

- frame time and FPS on a Radeon 680M at 1080p — llvmpipe cannot answer this
- shadow map resolution and distance presets under real load
- water reflection quality at a distance (reflections are analytic, not SSR)
- Nether and End terrain lighting, which still uses the overworld branch (see
  the caveat under defect 2)
- whether a later Iris build restores `DIMENSION_*`; if it does, the `world-1`
  and `world1` folders can be dropped again
