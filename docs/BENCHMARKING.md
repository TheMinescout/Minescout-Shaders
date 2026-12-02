# Benchmarking

The quality tiers in this pack are only meaningful if their cost is measured on
a real GPU. This page records what this development environment can and cannot
measure, and gives a reproducible procedure for the target machine.

## This environment: no hardware GPU

`tools/gpu_report.py` collects the facts. The run used for this branch reports:

| Field | Value |
| --- | --- |
| OS | Debian GNU/Linux 13 (trixie) |
| CPU | AMD EPYC 9B14 |
| Kernel | 6.8.0-1055-gke |
| DRM devices | none |
| PCI display | none |
| Renderer | not detected |
| Acceleration | **unavailable** |

There is no `/dev/dri`, no PCI display adapter, no `glxinfo`, and no
`vulkaninfo` in the container. The previous in-game runs in `tests.md` used
Mesa **llvmpipe**, a software rasteriser, at 854×480. That is valid evidence
that the pipeline renders correctly. It is **not** evidence of GPU performance,
and none of the numbers on this page should be read as a benchmark of a Radeon
680M or of any dedicated GPU.

What this branch therefore does and does not claim:

- **Validated:** every shader stage compiles in every profile, every integer
  enum branch, both boolean extremes, and all three dimension trees.
- **Validated:** the settings metadata is complete and every option is read by
  shader code.
- **Not measured:** frame rate, frame time, 1% lows, or the relative cost of
  any tier on real hardware.
- **Not measured:** whether Potato holds 60 FPS on a specific laptop, or
  whether Ultra is playable on a specific card. Those depend on resolution,
  CPU, GPU, driver, Minecraft version, world, and render distance.

No cloud GPU time, paid account, or purchase was used.

## Reproducible procedure for a Radeon 680M

The target machine from the README is a Radeon 680M at 1920×1080. Use the same
client versions for comparable numbers:

| Piece | Version |
| --- | --- |
| Minecraft | 26.3 |
| Fabric loader | 0.20.1 |
| Iris | 1.11.7+mc26.3 |
| Sodium | 0.9.2+mc26.3 |
| Java | 25 |
| OS | Bazzite Linux (or the distribution you actually use) |

### 1. Record the machine

```sh
python3 tools/gpu_report.py
```

Keep the output with the results. It prints the OS, CPU, DRM devices, PCI
display adapter, GLX vendor/renderer/version, Vulkan device/driver, and a
hardware/software classification. A Radeon 680M should report a renderer such
as `AMD Radeon 680M (RADV REMBRANDT)` and `Acceleration: hardware`.

If it says `software` or `unavailable`, stop: you are measuring a software
rasteriser, not the GPU.

### 2. Fix the scene

Use a fresh world with a known seed and a fixed viewpoint. In game:

```mcfunction
/gamemode creative
/gamerule doDaylightCycle false
/gamerule doWeatherCycle false
/time set 6000
/weather clear
/tp @s 0 80 0 90 0
```

Wait at least 60 seconds after loading or changing a preset so chunks,
shaders, and the GPU clocks settle. Do not move the camera during a run.

### 3. Fix the client settings

Record these, because they change the result:

- Resolution 1920×1080, fullscreen, V-Sync **off**.
- Render distance 8 and 12 (run both).
- Simulation distance equal to render distance.
- Graphics Fancy, smooth lighting on, clouds Fancy, particles All.
- Sodium settings left at their defaults unless you record the change.
- Iris shader pack: **Minescout Shaders**, with the preset under test.

Iris rebuilds the pipeline when the pack or dimension changes. Switch away and
back, or press `K` twice, after replacing the zip. A teleport is the cheapest
way to pick up a new build in another dimension.

### 4. Capture frame times

MangoHud can log frame times to CSV on Linux. Launch the client with:

```sh
MANGOHUD=1 \
MANGOHUD_CONFIG="output_folder=$HOME/minescout-bench,log_duration=60" \
<your normal launcher command>
```

After the warm-up, start the log and leave the camera still for 60 seconds.
The output folder receives a CSV with `fps` and/or `frametime` columns. If your
MangoHud build names the file differently, pass the path explicitly.

The repository's helper summarises any CSV with a `frametime` (milliseconds) or
`fps` column:

```sh
python3 tools/benchmark.py stats "$HOME/minescout-bench/MangoHud.log" \
  --drop-first 120
```

It prints average FPS, average frame time, 1% low, 0.1% low, and frame count.
For a matrix, pass several logs:

```sh
python3 tools/benchmark.py stats potato.csv low.csv medium.csv high.csv ultra.csv
```

`--json` is available for scripting. The script has unit tests in
`tests/test_tools.py`.

If MangoHud is not available, F3 shows average FPS and frame time, but it does
not give 1% lows. Record F3 numbers and say so.

### 5. Run the preset matrix

For each dimension, render distance, and preset:

| Dimension | Render distance | Presets |
| --- | --- | --- |
| Overworld | 8, 12 | Potato, Low, Medium, High, Ultra |
| Nether | 8, 12 | Potato, Low, Medium, High, Ultra |
| End | 8, 12 | Potato, Low, Medium, High, Ultra |

That is 30 runs. If time is short, do the Overworld at 8 and 12 first, then one
run per dimension at 12 for each preset. Always report which subset you ran.

Suggested result table:

| Dimension | RD | Preset | Avg FPS | Avg ms | 1% low | 0.1% low |
| --- | ---: | --- | ---: | ---: | ---: | ---: |
| Overworld | 12 | Potato | | | | |
| Overworld | 12 | Low | | | | |
| Overworld | 12 | Medium | | | | |
| Overworld | 12 | High | | | | |
| Overworld | 12 | Ultra | | | | |

### 6. Measure individual settings

Start from **Low** and change one option at a time. This is the only way to
know which setting owns the frame time on a particular GPU. Run each for 60
seconds at the same viewpoint.

| Change from Low | What it isolates |
| --- | --- |
| `SHADOWS_ENABLED` off | Whole shadow pass plus every shadow lookup |
| `shadowMapResolution` 512 / 1024 / 2048 / 4096 | Shadow map fill and bandwidth |
| `SHADOW_QUALITY` 1 / 2 / 3 / 4 | 4, 9, 9-wide, 25 taps per lit fragment |
| `SHADOW_SOFTNESS` 0.5 / 2.0 | Filter radius, same tap count |
| `SHADOW_STRENGTH` 0.0 / 1.0 | Shading math only, not pass cost |
| `AO_QUALITY` 0 / 1 / 2 | 0, 6, 12 depth samples in `final` |
| `FXAA` off / on | Five luma and two colour scene evaluations in `final` |
| `BLOOM_QUALITY` 0 / 1 / 2 | 8 or 16 `colortex0` taps in `final` |
| `WATER_WAVES` off / on | Three sine waves per water fragment |
| `WATER_REFLECTION` 0.0 / 1.5 | Sky reflection lookup per water fragment |
| `WATER_FOAM` off / on | Shore foam math per water fragment |
| `SKY_QUALITY` 1 / 3 | Gradient-only sky versus sun, moon, and glow |
| `CLOUD_SHADING` off / on | Directional cloud lighting |
| `DITHER` off / on | One hash per final pixel |

`SHADOW_STRENGTH` and `SHADOW_SOFTNESS` change the image but not the number of
shadow taps; expect little frame-time difference. `shadowMapResolution` is
quadratic, so 2048 is four times the map fill of 1024.

### 7. Capture comparable screenshots

For each preset, use the same viewpoint, time, weather, and dimension. `F2`
writes a screenshot, or with the harness:

```sh
python3 harness/drive.py shot "bench-low-overworld.png"
```

Capture at least Overworld noon, Overworld sunset, Overworld night, underwater,
Nether, and End. Keep the shader pack name and preset in the filename.

## Reporting template

```markdown
## Hardware
<output of tools/gpu_report.py>

## Client
Minecraft ..., Iris ..., Sodium ..., resolution ..., V-Sync ..., render distance ...

## Results
| Dimension | RD | Preset | Avg FPS | Avg ms | 1% low | 0.1% low |
| --- | ---: | --- | ---: | ---: | ---: | ---: |

## Feature costs
| Change from Low | Avg FPS | 1% low |
| --- | ---: | ---: |

## Notes
World seed, position, time, weather, any Sodium or driver changes, and which
runs were repeated.
```

## Design intent, not a measurement

The tiers are designed with the following expectations. They are hypotheses to
test with the procedure above, not benchmark results:

- **Potato** should be the cheapest by a wide margin: no shadow sampler means
  Iris skips the shadow pass, and the flat sky, still water, and disabled post
  effects remove the remaining per-pixel extras.
- **Low** is the shipped default and the Radeon 680M profile. It keeps the
  forward-shaded, single-1024²-shadow, low-bandwidth design that the pack was
  built around.
- **Medium** raises the shadow map to 2048², adds depth-only AO, cloud
  shading, foam, and dithering.
- **High** adds FXAA, one-ring bloom, a 160-block shadow distance, and a
  wider water reflection.
- **Ultra** adds a 4096² shadow map, 25-tap filtering, 192-block shadows, and
  two-ring bloom. It is intended for high-end cards, not integrated graphics.

If measurement disagrees with this ordering, change the defaults rather than
the story: the documentation should follow the GPU.
