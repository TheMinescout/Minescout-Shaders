# Testing

`make check` proves the GLSL compiles and the pack metadata is consistent, for
the root programs and for the mirrored Nether and End trees alike. It cannot
prove the pack *looks* right, because that depends on how Iris composes its
matrices at runtime. This page is the in-game checklist.

## Installing

1. `make pack` writes `dist/Minescout Shaders.zip`; it is committed, so a stale
   one fails `make check`.
2. Drop the zip into `.minecraft/shaderpacks/` (or the Prism instance's
   `shaderpacks` folder).
3. Options → Video Settings → Shader Packs → select **Minescout Shaders**.

Replacing the zip while the game is running and applying the *same* pack again
does nothing: Iris keeps the pipeline it already built. Select another pack, or
press `K` twice, or the frames you compare come from the old build.
4. Iris compiles on selection. Watch the log for `Failed to compile`.

## What "working" looks like

- Sun and moon are smooth circles, not 16×16 pixel textures.
- The sky has a visible zenith-to-horizon gradient, and stars at night.
- Terrain facing the sun is brighter than terrain facing away.
- Trees and walls cast shadows that line up with the sun's direction.
- Water reflects the sky, shows a sun glint when the sun is in front, and gets
  darker and greener with depth.
- Fog blends distant terrain into the sky colour at the horizon.
- Caves are dark but not pure black, and torches light the walls warmly.
- The settings screen shows six groups (Shadows, Lighting, Atmosphere, Water,
  Image, Effects) and 38 options, each with a label and a comment.
- Switching Potato → Low → Medium → High → Ultra changes the image in a way
  you can see, not only the numbers.

## Settings screen

`make check` proves every option is declared once, exposed on a screen, labelled
in `en_us.lang`, and read by shader code. It cannot prove Iris renders the
screen correctly. Check in game:

1. Open the pack settings. Every option in `shaders/lib/settings.glsl`
   appears exactly once, in the group named in `shaders.properties`.
2. Select each profile. The option values change to the profile's values, and
   the preset name appears in the screen.
3. Change one option at a time and confirm the intended effect:
   - `SHADOWS_ENABLED` off: shadows disappear, and the log no longer builds a
     shadow pass.
   - `shadowMapResolution` 512 → 4096: shadow edges get sharper or blockier.
   - `SHADOW_QUALITY` 1 → 4: shadow edges get softer; 4 is visibly softer and
     slower.
   - `SHADOW_STRENGTH` 0 → 1: shadowed ground goes from fully lit to dark.
   - `SKY_QUALITY` 3 → 1: the sun, moon, and halo disappear; the gradient
     remains.
   - `STARS` off: the night star field disappears.
   - `WATER_WAVES` off: the water surface goes flat.
   - `WATER_REFLECTION` 0: the sky reflection disappears; the water keeps its
     absorption and glint.
   - `WATER_FOAM` on: a pale band appears where water meets the shore.
   - `CLOUD_SHADING` on: cloud tops and sides gain a directional sun term.
   - `AO_QUALITY` 0 → 2: corners and contacts darken; 2 is smoother than 1.
   - `FXAA` on: hard diagonal edges soften.
   - `BLOOM_QUALITY` 0 → 2: bright surfaces gain a glow; 2 is wider.
   - `DITHER` on: banding in sky gradients breaks up into fine noise.
4. Change a setting that should be free (`SHADOW_SOFTNESS`, `SATURATION`,
   `CONTRAST`, `EXPOSURE`, `TONEMAP`) and confirm it changes the image without
   a visible frame-time change.

## Symptom, cause, where to look

| Symptom | Most likely cause | Look at |
| --- | --- | --- |
| Whole screen black | `final` is not reading the buffer gbuffers wrote | `final.fsh` sampler, `DRAWBUFFERS` in every gbuffers `.fsh` |
| Sky is black but terrain is fine | `gbuffers_skybasic` is drawing something opaque, or `final`'s depth test never sees 1.0 | `gbuffers_skybasic.fsh`, the `depth >= 1.0` branch in `final.fsh` |
| Sky renders but no sun or moon disc | `sunPosition`/`moonPosition` not in the space the code assumes | `sunDirPlayer()` in `lib/celestial.glsl` |
| Shadows are offset from their objects | shadow matrix composition | `playerToShadowScreen()` in `lib/space.glsl` |
| Shadows flicker or stripe (acne) | bias too small | `bias` and the normal offset in `lib/shadow.glsl` |
| Shadows look detached from the ground (peter-panning) | bias too large | same |
| Whole world is uniformly lit, no shadow | `shadowtex0` sampled in the wrong space, or the shadow pass writes nothing | `lib/shadow.glsl`, `shadow.fsh` |
| Everything is washed out and bright | lightmap decoding is returning 1.0 everywhere | `lightLevel()` in `lib/lightmap.glsl` |
| Everything is very dark | lightmap decoding is returning 0 everywhere | same |
| Caves are lit as if outdoors | the `smoothstep(0.0, 0.35, lm.y)` gate on direct light | `shadeSurface()` in `lib/lighting.glsl` |
| Water is fully opaque | the pack's alpha clamp is above the vanilla water alpha | `clamp(albedo.a, 0.30, 0.80)` in `lib/water.glsl` |
| Water is invisible | alpha clamp is below what the blend expects | same |
| Water is bright blue in the Nether | dimension branch missing | `MINESCOUT_OTHERWORLD` in `lib/celestial.glsl` |
| Nether/End has a blue sky | `backdrop()` fell through to the overworld path | `backdrop()` in `lib/sky.glsl` |
| Hand is pitch black at night | lightmap sampler not bound in `gbuffers_hand` | `shadeLightmapped()` in `lib/lighting.glsl` |
| Rain is invisible | `shadeSkyLit` result too dark, or alpha discarded | `gbuffers_weather.fsh` |
| Potato still has shadows | `SHADOWS_ENABLED` is still defined, so `shadow.glsl` declares `shadowtex0` | `profile.POTATO` in `shaders.properties`, `lib/shadow.glsl` |
| Potato has a black or flat sky | `SKY_QUALITY` 1 is intentional; check the gradient still spans zenith to horizon | `skyRadiance()` in `lib/sky.glsl` |
| AO looks like a dark halo around objects | depth-only AO sees a depth discontinuity as a corner | lower `AO_STRENGTH` or `AO_QUALITY` in `final.fsh` |
| FXAA smears the whole image | edge threshold too low, or FXAA is sampling the wrong buffer | `applyFXAA()` in `final.fsh` |
| Bloom washes out the sky | bloom is reading `colortex0` and the threshold is too low | `BLOOM_THRESHOLD` and `bloom()` in `final.fsh` |
| Foam covers open water | thickness is small because `depthtex1` is not bound or is wrong | `thickness` in `lib/water.glsl` |
| Cloud shading makes clouds black | `CLOUD_SHADING` is using a normal that points away from the sun | `shadeClouds()` in `lib/lighting.glsl`, `gbuffers_clouds.fsh` |
| Nether or End is too dark/bright | `NETHER_BRIGHTNESS` or `END_BRIGHTNESS` is at an extreme | `ambientLightColor()` in `lib/celestial.glsl` |
| Options are missing from the settings screen | Iris did not scan `lib/settings.glsl` for options, or the option is not on a `screen.*` line | `make check` reports both |
| Preset button does nothing | an option name in `shaders.properties` does not match a declaration | `make check` reports this |

## Checks in order

Do these in order; each one assumes the previous works.

1. **Load** — select the pack. No error in the log. The world renders.
2. **Sun direction** — `/time set 1000`, look at the sun. Shadows point away
   from it. `/time set 13000`, the moon takes over and shadows flip.
3. **Lightmap** — dig into a hill and place a torch. The wall near the torch
   is warm and bright, the far wall is dark. No torch means near-black.
4. **Sky** — `/time set 18000` (sunset). The horizon reddens and the zenith
   stays blue. `/time set 18000` then `/time set 6000` transitions smoothly.
5. **Stars** — `/time set 18000`, look up. Stars should twinkle and fade as
   the sun rises.
6. **Water** — stand at a shoreline. Reflections of the sky, a sun glint when
   the sun is in front of you, and a darker colour in deep water.
7. **Underwater** — swim down. The screen should go blue-green and get denser
   with distance, not a flat overlay.
8. **Fog** — look at the horizon from a hill. Distant terrain fades into the
   sky colour rather than a flat grey.
9. **Dimensions** — `/execute in minecraft:the_nether run tp` and check there
   is no blue sky and no sun shadows. Same for the End.
10. **Transparency** — glass, ice, stained glass, and leaves. Nothing should
    turn black or lose its tint.
11. **Entities** — mobs are lit and cast shadows; the held item is lit; item
    frames and armour stands look right.
12. **Weather** — `/weather rain`. Rain is visible, the sky greys out, and the
    sun dims.
13. **Presets** — apply Potato, Low, Medium, High and Ultra in turn. Each must
    compile without `Failed to compile`, and the image must change. Record a
    screenshot of the same viewpoint for each.
14. **Potato** — no shadows, no sun glint, no foam, no stars, a gradient-only
    sky, and no AO/FXAA/bloom. The log should show no shadow pass.
15. **Medium** — AO darkens corners, clouds gain a sun side, foam appears at a
    shoreline, and sky banding is dithered.
16. **High** — FXAA softens hard edges, bloom glows around bright surfaces, and
    the shadow distance reaches 160 blocks.
17. **Ultra** — the 4096² shadow map and 25-tap filter should look smoother
    than High, and two-ring bloom should be wider.
18. **Dimensions with each preset** — repeat the Nether and End checks for
    Potato and Ultra, the two extremes, to catch a missing dimension program or
    a dimension-only option.

## Performance

**Do not read frame rate from a software rasteriser.** This container has no
hardware GPU; the in-game correctness runs in `tests.md` used llvmpipe. Use the
procedure in `docs/BENCHMARKING.md` on a real Radeon 680M:

```
python3 tools/gpu_report.py
# then run the client with MangoHud, 1920x1080, V-Sync off, fixed scene
python3 tools/benchmark.py stats run.csv --drop-first 120
```

`tools/benchmark.py` reports average FPS, average frame time, 1% low, and 0.1%
low. Record render distance 8 and 12, and all three dimensions if time allows.
`docs/PERFORMANCE.md` explains which option owns which part of the frame.

## Reporting back

The most useful report is the log plus a screenshot per failing row above.
The log line to search for is `Failed to compile`, which Iris prints with the
program name and the GLSL error. `make check` covers the same errors offline,
so if it passes and the game still fails, the problem is in the runtime data
(matrices, uniforms, buffers) rather than the code.
