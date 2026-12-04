# Minescout Shaders

An Iris shader pack for Minecraft with realistic atmosphere and lighting,
built around one hard constraint: it has to run at 1920 × 1080 on a Radeon 680M
integrated GPU. It now scales from a genuinely lightweight **Potato** profile
up to a high-end **Ultra** profile, with a settings screen for each major
visual system.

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

The pack is developed against that setup. Actual performance depends on
resolution, CPU, GPU, drivers, Minecraft version, world, and render distance,
so the tiers below are starting points rather than guarantees.

## Quality tiers

| Preset | Intended hardware | What it changes |
| --- | --- | --- |
| **Potato** | Older laptops, weak integrated graphics | No shadow sampling (Iris skips the pass), 512²/32-block shadow settings, flat sky, still water, no reflections, glint, foam, stars, or post effects, Reinhard tone mapping |
| **Low** | Radeon 680M at 1080p; shipped default | One 1024² shadow map at 96 blocks, 9-tap filtering, forward lighting, animated water, sky reflection, ACES, vignette |
| **Medium** | Stronger integrated and entry-level dedicated GPUs | 2048² shadows at 128 blocks, depth-only AO, cloud shading, shore foam, dithering |
| **High** | Capable dedicated cards | 160-block shadows, 25-tap option available, FXAA, single-ring bloom, wider water reflection |
| **Ultra** | High-end dedicated cards | 4096² shadows, 192 blocks, 25-tap filtering, two-ring bloom, stronger sun glow and contrast |

**Low is the default and the Radeon 680M profile.** Potato is deliberately much
cheaper, not just Low with a smaller shadow map. High and Ultra add visible
effects rather than only larger numbers. See `docs/PERFORMANCE.md` for the cost
model and `docs/BENCHMARKING.md` for the measurement procedure.

## Settings

Every option is declared in `shaders/lib/settings.glsl` and exposed in the Iris
settings screen. The screen is grouped into **Shadows**, **Lighting**,
**Atmosphere**, **Water**, **Image**, and **Effects**, with 38 options in
total:

- Shadows: on/off, resolution, distance, filter width, filter radius, strength.
- Lighting: sunlight, ambient, minimum light, block light.
- Atmosphere: sky quality, sun glow, stars, sunset colour, fog, cloud shading,
  Nether brightness, End brightness.
- Water: waves, height, speed, reflection, absorption, glint, foam, foam
  strength.
- Image: exposure, tone mapping, saturation, contrast, vignette, dithering.
- Effects: AO quality and strength, FXAA, bloom quality, strength, threshold.

## What it does

- **One shadow map** cast from the sun or moon, with 4-, 9-, 9-wide, or 25-tap
  filtering and an optional strength control. Potato removes the pass entirely.
- **Forward-shaded lighting** with separate sky light, block light, and direct
  light. Torches are warm, caves are dark, and the sun only reaches surfaces
  that are actually exposed to the sky.
- **Analytic sky**: zenith-to-horizon gradient, sun and moon discs, a star
  field, reddening around sunrise and sunset, and an adjustable sun halo. A
  cheaper gradient-only mode is available for low-end machines.
- **Water** with animated wave normals, adjustable speed, sky reflection, a sun
  glint, depth-based absorption, and optional shoreline foam.
- **Atmospheric fog** that blends distant terrain into the sky colour, plus
  separate underwater and lava fog. Cloud shading adds a directional sun term
  to vanilla clouds.
- **Tone mapping** with a choice of Reinhard, ACES, or Uncharted 2, then
  exposure, saturation, contrast, dithering, and an optional vignette.
- **Optional post effects**: depth-only ambient occlusion, FXAA, and a
  single-pass bloom. All three run inside `final`, so they add no
  full-resolution buffer.
- **Dimension-specific lighting** for the Nether and the End, with adjustable
  ambient brightness for each.

The Nether and the End get a flat fog backdrop, flat ambient light and no direct
sunlight, because neither has a sun.

## Install

Download **[Minescout-Shaders.zip](https://github.com/TheMinescout/Minescout-Shaders/raw/refs/heads/main/dist/Minescout%20Shaders.zip)**
from the repository's current packaged build, drop it into your instance's
`shaderpacks` folder, and select **Minescout Shaders** in Options → Video Settings → Shader Packs.

Do not use the repository's *Download ZIP* button. That archive unpacks to
`Minescout-Shaders-main/shaders/...` and carries the docs, tools and harness
with it; Iris needs `shaders/` at the top level of the archive, so it will not
load.

To build it yourself:

```
make pack     # writes dist/Minescout Shaders.zip
```

Presets: **POTATO**, **LOW**, **MEDIUM**, **HIGH**, **ULTRA**. LOW is the
default and the Radeon 680M profile.

## Develop

```
make check   # compile every stage and variant, validate metadata, run tests
make pack    # rebuild dist/Minescout Shaders.zip
```

`make check` needs `glslangValidator` (`apt install glslang-tools`). It expands
`#include` the way Iris does, compiles every stage for the shipped defaults,
all five profiles, all-booleans-off and all-booleans-on, every boolean flipped
on its own, every value of every integer enum, and all three dimensions — 3774
compilations in the current tree — and reports errors against the original file
and line. It also checks `DRAWBUFFERS` targets, duplicate option declarations,
screens, profiles, sliders, lang labels, that every option is exposed and read
by shader code, and that the generated dimension trees and committed archive
are current. Finally it runs the unit tests in `tests/`.

Neither `make check` nor any offline tool can tell you whether the pack *looks*
right, because that depends on how Iris builds its matrices at runtime.
`docs/TESTING.md` is the in-game checklist, written as a symptom → cause table
so a broken first run points somewhere specific. `docs/BENCHMARKING.md` records
why this container cannot measure GPU performance and gives the procedure for a
real Radeon 680M.

## Layout

```
shaders/          the pack itself
  lib/            shared GLSL; every option lives in lib/settings.glsl
  lang/           settings screen labels
  *.vsh, *.fsh    17 programs: shadow, 15 gbuffers_*, final
  world-1/, world1/  generated full pipeline mirrors for the Nether and the End
docs/             architecture, performance, testing, benchmarking, plan
tools/            sync_dimensions.py, validate.py, package_pack.py,
                  gpu_report.py, benchmark.py
tests/            metadata/tool unit tests and in-game screenshots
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

**Base pack runs in game.** The original pipeline has been loaded in Minecraft
26.3 with Iris 1.11.7 and Sodium 0.9.2, and the checklist in `docs/TESTING.md`
was run against it. All three dimensions render terrain, sky and water
correctly.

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

**The tier and settings work in this branch is validated offline.** All 3774
stage/variant compilations pass, every option is exposed and read, and the
dimension mirrors and archive are current. The new AO, FXAA, bloom, foam, cloud
shading, and sky-quality paths have not yet been run in a live client in this
environment, so they still need the in-game pass described in
`docs/TESTING.md`.

**Frame rate is not verified.** This container has no hardware GPU: no
`/dev/dri`, no PCI display adapter, and no GLX or Vulkan renderer. The earlier
in-game runs used Mesa llvmpipe, a software rasteriser, so they prove
correctness and say nothing about a Radeon 680M. `docs/BENCHMARKING.md` records
the limitation and gives a reproducible MangoHud procedure and the
`tools/benchmark.py` analyser for the real machine.

Known limitations:

- No screen-space reflections, volumetric light, PBR materials, or temporal
  anti-aliasing.
- Shadows use a single map (512² to 4096² by preset); there are no cascades, so
  shadow quality falls off with distance.
- Ambient occlusion is depth-only. It has no normal buffer, so it can produce
  small halos at depth discontinuities.
- Bloom is a single-pass ring approximation, not a multi-scale bloom chain.
- FXAA is a simplified edge-aware filter, not a full FXAA 3.11 implementation.
- No temporal effects, so there is no ghosting and no temporal denoising.

## License

Not chosen yet. Do not redistribute until a license is added.
