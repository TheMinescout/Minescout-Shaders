# Performance

Target: 1920 × 1080 at 60 Hz on a Radeon 680M (RDNA2, 12 CUs, shared memory).
That GPU has plenty of shading throughput for a pack this size and very little
spare bandwidth, so every decision below is about pixels moved, not
instructions executed.

## Where the cost is

| Cost | Rough size | Notes |
| --- | --- | --- |
| Shadow map | `shadowMapResolution²` | 1024² depth = 4 MiB written once per frame |
| Shadow lookups | 4 or 9 taps per lit fragment | The dominant per-pixel cost |
| `colortex0` | 1920×1080×4 B | Written by gbuffers, read by `final` |
| `final` | one full-screen pass | Sky, fog, tone map |
| Water | one extra pass over water pixels | Analytic, no screen-space reads except `depthtex1` |

There is no second full-resolution buffer and no multi-pass blur, which is
where most packs spend their bandwidth budget.

## Options that actually change the cost

| Option | Effect |
| --- | --- |
| `shadowMapResolution` | Quadratic. 512 is 4× cheaper than 1024, 2048 is 4× more expensive. |
| `shadowDistance` | Changes the shadow projection, not the map size. Larger values need more bias and give softer, blurrier shadows. |
| `SHADOW_QUALITY` | 1 = 4 taps, 2 = 9 taps, 3 = 9 taps at a wider radius. |
| `WATER_WAVES` | Off skips the wave normal function and uses the geometry normal. |
| `WATER_REFLECTION` | 0 skips the sky reflection lookup entirely. |
| `FOG_STRENGTH` | 0 removes the fog blend but the fog colour is still computed. |
| `STARS` | Off removes a hash and a `sin` per sky pixel. |
| `TONEMAP` | Reinhard is a divide; ACES is a few more multiplies; Uncharted 2 is the most expensive. |

## Presets

`LOW` is meant to be indistinguishable in cost from vanilla plus shadows:
512² shadow map, 64 blocks, 4 taps, no waves, no reflections, Reinhard.
`MEDIUM` is the default shipped configuration. `HIGH` and `ULTRA` mostly buy
shadow softness and distance.

## What to measure first

Frame time with the pack at `LOW`, `MEDIUM` and `HIGH` at a fixed position and
time of day. If `LOW` and `HIGH` differ by more than about 20%, the shadow map
is the bottleneck and lowering `shadowMapResolution` is the first lever. If
they are nearly identical, the cost is per-pixel shading and `SHADOW_QUALITY`
is the lever.

A cold shader compile is a one-off cost paid at pack load and on every option
change. It is CPU-bound and unrelated to frame rate.

## Things this pack deliberately does not do

- No supersampling, TAA, or FXAA. At 1080p on this GPU, MSAA is cheap but
  adding a resolve pass is not.
- No screen-space reflections. Sky reflection plus a sun glint is a fraction
  of the cost and does not smear at screen edges.
- No volumetric clouds. Vanilla clouds, lit and fogged, are nearly free.
- No bloom. It needs a downsample chain and a blur, which is the single most
  expensive thing a pack can add.
