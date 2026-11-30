# Minescout Shaders

An Iris shader pack for Minecraft with realistic atmosphere and lighting,
built around one hard constraint: it has to run at 1920 × 1080 on a Radeon 680M
integrated GPU.

Not an OptiFine pack, not a Fabric mod. A GLSL zip with no Java and no build
step beyond zipping the folder.

## Target

| | |
| --- | --- |
| Minecraft | 26.3 |
| Loader | Fabric 0.20.1 |
| Shaders | Iris 1.11.7+mc26.3, Sodium 0.9.2+mc26.3 |
| OS | Bazzite Linux (GNOME), Prism Launcher 11.1.1 |
| Display | 1920 × 1080, 60 Hz |
| GPU | Radeon 680M (RDNA2 integrated) |
| Java | Microsoft OpenJDK 25.0.1 as the Prism per-instance runtime |

The pack is developed against that setup and has not been tested elsewhere.

## What it does

- **One shadow map** cast from the sun or moon, with four softness levels.
- **Forward-shaded lighting** with separate sky light, block light, and direct
  light. Torches are warm, caves are dark, and the sun only reaches surfaces
  that are actually exposed to the sky.
- **Analytic sky**: zenith-to-horizon gradient, sun and moon discs, a star
  field, and reddening around sunrise and sunset.
- **Water** with animated wave normals, sky reflection, a sun glint, and
  depth-based absorption driven by the gap between the water surface and the
  opaque floor behind it.
- **Atmospheric fog** that blends distant terrain into the sky colour, plus
  separate underwater and lava fog.
- **Tone mapping** with a choice of Reinhard, ACES, or Uncharted 2, then
  saturation and an optional vignette.

The Nether and the End get a flat fog backdrop and no direct sunlight, because
neither has a sun.

## Install

```
make pack
```

Then copy `build/Minescout Shaders.zip` into your instance's `shaderpacks`
folder and select **Minescout Shaders** in Options → Video Settings → Shader
Packs.

Presets: **LOW**, **MEDIUM**, **HIGH**, **ULTRA**. MEDIUM is the default.

## Develop

```
make check   # compile every stage and validate pack metadata
make pack    # build build/Minescout Shaders.zip
```

`make check` needs `glslangValidator` (`apt install glslang-tools`). It expands
`#include` the way Iris does, compiles all 36 stages across four option
variants and three dimensions — 432 compilations — and reports errors against
the original file and line. It also checks `DRAWBUFFERS` targets, option
declarations, and every option named in `shaders.properties`.

Neither `make check` nor any offline tool can tell you whether the pack *looks*
right, because that depends on how Iris builds its matrices at runtime.
`docs/TESTING.md` is the in-game checklist, written as a symptom → cause table
so a broken first run points somewhere specific.

## Layout

```
shaders/          the pack itself
  lib/            shared GLSL; every option lives in lib/settings.glsl
  lang/           settings screen labels
  *.vsh, *.fsh    18 programs: shadow, 16 gbuffers_*, final
docs/             architecture, performance, testing, plan
tools/            validate.py, package_pack.py
```

See `docs/ARCHITECTURE.md` for why there is no deferred or composite pass, and
`docs/PERFORMANCE.md` for where the frame time goes.

## Status

**Compiles, not yet verified in game.** Every stage is checked by
`glslangValidator` in four option configurations and three dimensions, and the
pack metadata is checked for consistency. It has not been loaded into Minecraft
yet, so the visual result is unproven.

Known limitations:

- No ambient occlusion, screen-space reflections, bloom, volumetric light, or
  PBR materials.
- Shadows use a single 1024² map by default; there are no cascades, so shadow
  quality falls off with distance.
- No temporal effects, so there is no ghosting and no temporal denoising.

## License

Not chosen yet. Do not redistribute until a license is added.
