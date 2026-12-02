# Development Plan

## Done

- [x] Confirm the target: Minecraft 26.3, Fabric 0.20.1, Iris 1.11.7,
      Sodium 0.9.2, Bazzite Linux, Radeon 680M, 1080p60.
- [x] Replace the pass-through scaffold with a real pipeline:
      shadow → gbuffers → final.
- [x] Shared `lib/` with options, uniforms, space conversions, shadow sampling,
      lightmap decoding, lighting, sky, fog, water, and tone mapping.
- [x] 17 programs: `shadow`, `final`, and 15 `gbuffers_*`.
- [x] Five complete profiles (Potato, Low, Medium, High, Ultra) and 38 options
      on six settings screens, with an `en_us.lang` label file.
- [x] Low is the shipped default and the Radeon 680M profile. Potato removes
      the shadow pass, sky extras, water extras, and all post effects.
- [x] Optional depth-only AO, FXAA, single-pass bloom, cloud shading, shore
      foam, water speed/glint, dimension brightness, contrast, and dithering.
- [x] Offline validation: 3774 stage/variant compilations across the shipped
      defaults, all profiles, boolean extremes, every boolean flip, every
      integer enum value, and all three dimensions, plus metadata checks.
- [x] Unit tests for pack metadata, the benchmark analyser, and GPU report.
- [x] Packaging script, Makefile, CI workflow, GPU report, and benchmark
      procedure.

## Next: in-game verification

- [ ] Run the expanded checklist in `docs/TESTING.md` on the real Radeon 680M,
      including Potato and Ultra in all three dimensions.
- [ ] Verify the settings screen shows all 38 options and that each profile
      applies cleanly.
- [ ] Check the new AO, FXAA, bloom, foam, cloud shading, and sky-quality paths
      for artifacts.
- [ ] Record a frame-time baseline for each preset at 1080p, render distance 8
      and 12, using `docs/BENCHMARKING.md`.
- [ ] Fix whatever the run exposes. If a tier's ordering is wrong, change the
      defaults rather than the story.

## Then, in this order

1. Tune the new effects against screenshots. Do not add another effect until
   the current ones are settled.
2. If AO has visible halos, consider a small depth-aware blur or a cheap
   normal reconstruction. Measure before adding a buffer.
3. Improve water further: refraction offset, a better wave spectrum, and
   shoreline foam tuning, each behind its own toggle.
4. Contact shadows or a second shadow cascade only if the 680M has headroom.
5. PBR material support (`normals`, `specular` samplers) as an opt-in that
   degrades gracefully when the resource pack has no PBR maps.

## Engineering rules

- Keep the default profile conservative and the Low profile cheap.
- Potato must remain genuinely lightweight. Do not let a new effect leak into
  it through a default value.
- Do not add an effect without a toggle and a measured cost.
- Keep shader stages small; put shared code in `lib/`.
- Run `make check` before every commit. A pack that compiles but renders
  incorrectly is not finished.
- Never add a full-resolution buffer without measuring the bandwidth cost on
  the target GPU.
