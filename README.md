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

The Nether and the End get a flat fog backdrop, flat ambient light and no direct
sunlight, because neither has a sun.

## Install

Download **[Minescout-Shaders.zip](https://github.com/TheMinescout/Minescout-Shaders/releases/latest/download/Minescout-Shaders.zip)**
from the latest release, drop it into your instance's `shaderpacks` folder, and
select **Minescout Shaders** in Options → Video Settings → Shader Packs.

Do not use the repository's *Download ZIP* button. That archive unpacks to
`Minescout-Shaders-main/shaders/...` and carries the docs, tools and harness
with it; Iris needs `shaders/` at the top level of the archive, so it will not
load.

To build it yourself:

```
make pack     # writes dist/Minescout Shaders.zip
```

Presets: **LOW**, **MEDIUM**, **HIGH**, **ULTRA**. MEDIUM is the default.

## Develop

```
make check   # compile every stage, validate metadata, verify the trees and dist/
make pack    # rebuild dist/Minescout Shaders.zip
```

`make check` needs `glslangValidator` (`apt install glslang-tools`). It expands
`#include` the way Iris does, compiles all 34 stages across four option
variants and three dimensions — 408 compilations — and reports errors against
the original file and line. It also checks `DRAWBUFFERS` targets, option
declarations, and every option named in `shaders.properties`, and fails if the
generated dimension trees or the committed archive are stale.

Neither `make check` nor any offline tool can tell you whether the pack *looks*
right, because that depends on how Iris builds its matrices at runtime.
`docs/TESTING.md` is the in-game checklist, written as a symptom → cause table
so a broken first run points somewhere specific.

## Layout

```
shaders/          the pack itself
  lib/            shared GLSL; every option lives in lib/settings.glsl
  lang/           settings screen labels
  *.vsh, *.fsh    17 programs: shadow, 15 gbuffers_*, final
  world-1/, world1/  generated full pipeline mirrors for the Nether and the End
docs/             architecture, performance, testing, plan
tools/            sync_dimensions.py, validate.py, package_pack.py
```

A dimension folder is not a set of patches over the root pack: Iris builds that
dimension's pipeline from the folder alone, so any program missing from it does
not run at all. `shaders/world-1/` and `shaders/world1/` therefore mirror every
root program with both stages — 34 files each, with `MINESCOUT_NETHER` or
`MINESCOUT_END` defined at the top. `tools/sync_dimensions.py` generates them;
do not edit them by hand.

See `docs/ARCHITECTURE.md` for why there is no deferred or composite pass, and
`docs/PERFORMANCE.md` for where the frame time goes.

## Status

**Runs in game.** The pack has been loaded in Minecraft 26.3 with Iris 1.11.7
and Sodium 0.9.2, and the checklist in `docs/TESTING.md` was run against it. All
three dimensions render terrain, sky and water correctly.

The first run found four defects — a shader that stopped the pack loading at
all, missing dimension detection, black water side faces, and banding on the
water surface. A second run, after the dimension and water work, found a fifth:
Iris treats a dimension folder as a replacement pipeline rather than a set of
patches, so the Nether and End folders that held only `final.fsh` dropped every
gbuffers pass and rendered no terrain. That one was fixed in
[PR #4](https://github.com/TheMinescout/Minescout-Shaders/pull/4) by generating
a full mirror of the program tree in each dimension folder. All five are fixed;
root causes, before/after screenshots and the verification notes are in
[`tests.md`](tests.md).

Frame rate on a Radeon 680M is still unmeasured: the test run used a software
rasteriser (llvmpipe), so the 1080p60 target is not verified.

Known limitations:

- No ambient occlusion, screen-space reflections, bloom, volumetric light, or
  PBR materials.
- Shadows use a single 1024² map by default; there are no cascades, so shadow
  quality falls off with distance.
- No temporal effects, so there is no ghosting and no temporal denoising.

## License

Not chosen yet. Do not redistribute until a license is added.
