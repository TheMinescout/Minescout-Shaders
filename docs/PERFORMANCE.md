# Performance

Target: 1920 × 1080 at 60 Hz on a Radeon 680M (RDNA2, 12 CUs, shared memory).
That GPU has plenty of shading throughput for a pack this size and very little
spare bandwidth, so every decision below is about pixels moved, not
instructions executed.

## Honesty note

This container has no hardware GPU: no `/dev/dri`, no PCI display adapter, and
no GLX or Vulkan renderer. The in-game correctness runs recorded in `tests.md`
used Mesa llvmpipe, a software rasteriser. **No tier in this branch has a
measured GPU frame rate.** The tier descriptions below are design intent and a
cost model, not benchmark results. `docs/BENCHMARKING.md` has the reproducible
procedure for a real Radeon 680M, and `tools/benchmark.py` turns a MangoHud log
into average FPS, frame time, and 1% / 0.1% lows.

## Tiers

| Preset | Design target | Relative cost | Main cost drivers |
| --- | --- | --- | --- |
| Potato | Old laptops, weak integrated graphics | Lowest | No shadow pass, no AO/FXAA/bloom, gradient sky, still water, no glint or foam |
| Low | Radeon 680M at 1080p, shipped default | Baseline | 1024² shadow, 9 taps, waves, sky reflection, ACES |
| Medium | Stronger integrated / entry dedicated | Above Low | 2048² shadow, AO 6 samples, cloud shading, foam, dithering |
| High | Capable dedicated card | Well above Low | 2048² shadow at 160 blocks, AO 12 samples, FXAA, one-ring bloom |
| Ultra | High-end dedicated card | Highest | 4096² shadow, 25 taps, 192 blocks, FXAA, two-ring bloom |

Low is the profile the pack was designed around. Potato is not "Low with a
smaller shadow map": it removes the shadow sampler, which makes Iris skip the
shadow pass, and compiles out the sky extras, water extras, and all post
effects. High and Ultra add visible effects, not just larger numbers.

## Where the cost is

| Cost | Rough size | Notes |
| --- | --- | --- |
| Shadow map | `shadowMapResolution²` | 1024² depth = 4 MiB written once per frame; 2048² = 16 MiB; 4096² = 64 MiB |
| Shadow lookups | 4, 9, 9-wide, or 25 taps per lit fragment | The dominant per-pixel cost on Low and above |
| `colortex0` | 1920×1080×4 B | Written by gbuffers, read by `final` |
| `final` | one full-screen pass | Sky, fog, tone map, optional AO/FXAA/bloom |
| AO | 6 or 12 `depthtex0` taps per non-sky pixel | Only when `AO_QUALITY` is 1 or 2 |
| FXAA | 5 luma + 2 colour scene evaluations | Only on non-sky pixels when `FXAA` is on |
| Bloom | 8 or 16 `colortex0` taps per pixel | Only when `BLOOM_QUALITY` is 1 or 2 |
| Water | one extra pass over water pixels | Analytic waves, one reflection lookup, one `depthtex1` read |

There is no second full-resolution buffer and no multi-pass blur. AO, FXAA and
bloom reuse `depthtex0` and `colortex0` inside `final`, which is where most
packs spend their bandwidth budget.

## Options that actually change the cost

| Option | Effect |
| --- | --- |
| `SHADOWS_ENABLED` | Off removes the shadow pass and every shadow tap. The biggest single lever. |
| `shadowMapResolution` | Quadratic. 512 is 4× cheaper than 1024, 2048 is 4× more, 4096 is 16× more. |
| `shadowDistance` | Changes the shadow projection and how much geometry the pass draws, not the map size. |
| `SHADOW_QUALITY` | 1 = 4 taps, 2 = 9, 3 = 9 at a wider radius, 4 = 25. |
| `SHADOW_SOFTNESS` | Changes the filter radius, not the tap count. Cheap. |
| `SHADOW_STRENGTH` | Shading math only. Cheap. |
| `WATER_WAVES` | Off skips three sine waves per water fragment. |
| `WATER_WAVE_SPEED` | Animation only. No cost difference. |
| `WATER_REFLECTION` | 0 skips the sky reflection lookup at runtime. |
| `WATER_SPECULAR` | Off removes the glint. |
| `WATER_FOAM` | Adds a little math per water fragment. Cheap. |
| `SKY_QUALITY` | 1 skips the sun, moon, and halo; 2 skips the moon and halo. Sky pixels only. |
| `SKY_GLOW` | Shading only. |
| `STARS` | Off removes a hash and a `sin` per sky pixel. |
| `FOG_STRENGTH` | 0 removes the fog blend but the fog colour is still computed. |
| `CLOUD_SHADING` | Adds a normal transform and a dot product per cloud fragment. Cheap. |
| `AO_QUALITY` | 0, 6, or 12 depth taps per non-sky pixel. |
| `FXAA` | Adds five luma and two colour scene evaluations per non-sky pixel. |
| `BLOOM_QUALITY` | 0, 8, or 16 `colortex0` taps per pixel. |
| `DITHER` | One hash per final pixel. Cheap. |
| `CONTRAST`, `SATURATION`, `EXPOSURE`, `TONEMAP` | Shading only. |
| `VIGNETTE` | Shading only. |

## What to measure first

Frame time with the pack at Potato, Low, Medium, High and Ultra at a fixed
position and time of day. Then isolate the biggest term:

1. Run Low, then Low with `SHADOWS_ENABLED` off. The difference is the whole
   shadow pass plus every shadow tap.
2. If that difference is large, sweep `shadowMapResolution` 512 → 4096 at a
   fixed `SHADOW_QUALITY`. The map cost should scale roughly quadratically.
3. If it is small, sweep `SHADOW_QUALITY` 1 → 4. That isolates per-fragment
   shadow taps.
4. On Medium and above, toggle `AO_QUALITY`, `FXAA` and `BLOOM_QUALITY` one at
   a time. These are the only new full-screen costs.
5. On a water-heavy scene, toggle `WATER_WAVES` and `WATER_REFLECTION`.

A cold shader compile is a one-off cost paid at pack load and on every option
change. It is CPU-bound and unrelated to frame rate.

## Things this pack deliberately does not do

- No deferred rendering or G-buffer. Adding a full-resolution normal or
  material buffer is a bandwidth decision that the 680M cannot afford without
  measurement.
- No screen-space reflections. Sky reflection plus a sun glint is a fraction
  of the cost and does not smear at screen edges.
- No volumetric clouds or light shafts.
- No PBR material channels.
- No temporal anti-aliasing or temporal denoising. Every frame is independent,
  so there is no ghosting to debug.
- No bloom chain. The shipped bloom is a single-pass ring approximation, not a
  downsample/blur/upsample chain.
- No cascaded shadow maps. One map covers the whole shadow distance.
