# Development Plan

## Done

- [x] Confirm the target: Minecraft 26.3, Fabric 0.20.1, Iris 1.11.7,
      Sodium 0.9.2, Bazzite Linux, Radeon 680M, 1080p60.
- [x] Replace the pass-through scaffold with a real pipeline:
      shadow → gbuffers → final.
- [x] Shared `lib/` with options, uniforms, space conversions, shadow sampling,
      lightmap decoding, lighting, sky, fog, water, and tone mapping.
- [x] 18 programs: `shadow`, `final`, and 16 `gbuffers_*`.
- [x] Option system with 4 presets and an `en_us.lang` label file.
- [x] Offline validation: 432 stages compiled across 4 option variants and 3
      dimensions, plus metadata checks.
- [x] Packaging script, Makefile and a CI workflow.

## Next: first in-game run

- [ ] Load the pack on the target machine and work through
      `docs/TESTING.md`.
- [ ] Fix whatever the first run exposes. The three most likely candidates are
      the shadow matrix composition, the lightmap coordinate convention, and
      whether Iris picks up options declared in an included file.
- [ ] Record a frame-time baseline for each preset at 1080p.

## Then, in this order

1. Tune the existing lighting against screenshots. No new effects until the
   default look is settled.
2. Add optional screen-space ambient occlusion in `final`, behind a toggle,
   only if the measured cost is small.
3. Improve water: refraction offset, better wave spectrum, and shoreline
   foam, each behind its own toggle.
4. Better clouds. Vanilla cloud geometry is nearly free; shading them with a
   simple light-direction term is the next cheap win.
5. Contact shadows or a second shadow cascade only if the 680M has headroom.
6. PBR material support (`normals`, `specular` samplers) as an opt-in that
   degrades gracefully when the resource pack has no PBR maps.

## Engineering rules

- Keep the default profile conservative and the LOW profile cheap.
- Do not add an effect without a toggle and a measured cost.
- Keep shader stages small; put shared code in `lib/`.
- Run `make check` before every commit. A pack that compiles but renders
  incorrectly is not finished.
- Never add a full-resolution buffer without measuring the bandwidth cost on
  the target GPU.
