# Development Plan

## First task: make the baseline load

- [ ] Identify CPU, GPU, driver version, and installed RAM on the Bazzite machine.
- [ ] Confirm Minecraft 26.3 and Iris 1.11.7 shader-pack compatibility.
- [ ] Confirm whether the current Iris version accepts the legacy GLSL 1.20 compatibility shaders in this scaffold.
- [ ] Launch the pack and resolve every compile/link error.
- [ ] Confirm terrain, water, entities, sky, weather, Nether, and End render correctly.
- [ ] Record baseline FPS/frame-time with shaders off and on at 1920 × 1080.

## Then implement in this order

1. Shared uniforms, common GLSL utilities, and color pipeline.
2. Sun/sky gradients, fog, and time-of-day color.
3. Directional lighting and dynamic shadows with quality controls.
4. Water appearance and reflections.
5. Clouds and atmospheric scattering approximations.
6. Optional PBR material inputs.
7. Profiling, presets, and compatibility testing.

## Engineering rules

- Keep shader stages small and modular; put shared functions in `lib/`.
- Do not add an effect until its cost can be measured and it has a quality toggle.
- Provide Low / Medium / High options for expensive features.
- Prefer graceful fallbacks when a resource pack lacks PBR maps.
- Test after each rendering change. A pack that compiles but renders incorrectly is not complete.
- Keep the default profile conservative.
