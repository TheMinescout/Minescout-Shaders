# Shader source

This directory is the Iris shader-pack root. Keep Iris-facing shader stages and configuration here.

The current GLSL files are deliberately simple pass-through scaffolding. They are not the final lighting, water, sky, cloud, shadow, or PBR implementation. Validate the pack against Minecraft 26.3 and Iris 1.11.7 before building on it.

Suggested future organization:

- `lib/` — shared GLSL functions and uniforms
- `program/` — larger reusable rendering stages, if the pack structure calls for them
- `lang/` — localized option labels, if needed

Keep expensive effects configurable and preserve a low-cost default.
