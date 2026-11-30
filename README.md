# Minescout Shaders

A custom Iris shader pack focused on realistic atmosphere and lighting without sacrificing playable performance.

## Target setup

The first development target is the author's current setup:

- Minecraft **26.3** (vanilla game, not a modpack)
- **Fabric** with Iris **1.11.7** and Sodium **0.9.2**
- Prism Launcher on **Bazzite Linux (GNOME)**
- Display: **1920 × 1080, 60 Hz**
- Hardware: AZW SER mini PC — exact CPU, GPU, and memory still need to be identified

The pack should remain an Iris shader pack and should not require OptiFine. Confirm all version and shader-language assumptions against the actual target before implementing features.

## Visual direction

The goal is a realistic, cinematic Minecraft look with a deliberate performance budget:

- Physically inspired, restrained lighting and dynamic shadows
- Attractive water with reflections, transparency, and readable underwater visuals
- Volumetric-looking clouds and atmospheric depth
- Natural sunrises, sunsets, and time-of-day color changes
- Optional PBR/material support where available, without making a PBR resource pack mandatory
- A cohesive image: realistic, but still recognizably Minecraft

## Performance priorities

Performance is a first-class requirement, not a later optimization pass.

1. Establish a stable baseline before adding expensive effects.
2. Keep default render resolution native; avoid mandatory supersampling.
3. Prefer screen-space and low-cost approximations where they provide a good visual result.
4. Make expensive effects configurable and provide sensible low/medium/high presets.
5. Avoid unnecessarily large shadow maps, excessive shadow distance, costly ray marching, and multiple full-resolution passes by default.
6. Profile each feature independently and document its approximate cost.
7. Never trade basic world readability or stable frame pacing for a marginal visual improvement.

The initial target is smooth play at 1920 × 1080 on the target mini PC. Do not promise a specific FPS until the hardware is identified and the pack is benchmarked.

## Repository layout

- `shaders/` — Iris shader-pack source and configuration.
- `docs/` — design notes, compatibility notes, and profiling guidance.
- `LICENSE` — project license (to be selected before distribution).

The shader files currently form a minimal starting point. They are not the finished visual implementation.

## Development roadmap

### Phase 1 — Confirm the target and establish a working baseline
- Identify the exact CPU, GPU, driver, and installed RAM.
- Launch the current Minecraft instance with Iris and a minimal shader pack.
- Confirm the shader-pack format and supported GLSL version for Minecraft 26.3 / Iris 1.11.7.
- Verify that the starter pack loads without shader compile errors.
- Record a no-shader baseline and a shader-enabled baseline at 1920 × 1080.

### Phase 2 — Core rendering
- Implement a stable color pipeline and exposure/tonemapping.
- Add directional sunlight, ambient lighting, and configurable dynamic shadows.
- Keep the default settings conservative.

### Phase 3 — Atmosphere and water
- Add sky color gradients, sun/moon treatment, fog, and atmospheric depth.
- Develop clouds with scalable quality settings.
- Implement water shading, surface detail, reflections, and underwater fog.

### Phase 4 — Materials and polish
- Add optional PBR texture channels and material response.
- Refine shadow filtering, contact shading, and environmental effects.
- Tune sunrise/sunset transitions and weather.

### Phase 5 — Performance and compatibility
- Profile every major pass and quality setting.
- Optimize for the target hardware and verify stable gameplay.
- Test common dimensions: terrain, water, entities, particles, weather, Nether, and End.
- Document known limitations and supported versions.

## Instructions for the next developer

Start with **Phase 1**, not with expensive visual effects. Inspect the repository and target environment details, validate the Iris shader-pack structure for the exact Minecraft/Iris versions, then make the smallest pack that loads reliably. Keep changes modular, explain assumptions, and test in-game after each rendering stage. Do not add a large collection of unrelated performance mods; this project is the shader pack itself.

## Current status

**Early scaffold — not yet a finished or verified shader pack.** The source files are intentionally minimal. Compatibility and in-game rendering still need to be tested on the target setup.
