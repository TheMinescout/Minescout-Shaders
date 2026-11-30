# Shader source

This directory is the Iris shader-pack root. Everything here is what ends up
inside the distributed zip, under `shaders/`.

## Layout

- `lib/` — shared GLSL. Every option lives in `lib/settings.glsl`; every
  library declares the samplers it uses and nothing else.
- `lang/` — option labels and tooltips for the settings screen.
- `shaders.properties` — which options appear on which screen, and the presets.
- `shadow.*`, `gbuffers_*.*`, `final.*` — the programs themselves.

## Conventions

- All programs are `#version 330 compatibility` and use the legacy attributes
  (`gl_Vertex`, `gl_Color`, `gl_MultiTexCoord0/1`, `ftransform`). Iris patches
  these to the core profile internally; the compatibility profile is the
  better-supported path.
- Vertex shaders define `MC_VSH` before including `lib/varyings.glsl`, so the
  vertex and fragment stages share one declaration list.
- `gl_FragData[0]` plus a `/* DRAWBUFFERS:0 */` comment for gbuffers programs.
  `final.fsh` writes `gl_FragColor` and has no `DRAWBUFFERS`, because it goes
  to the backbuffer.
- `shadow.fsh` writes no colour at all; the pass is depth-only.

## Validation

`make check` from the repository root expands every `#include`, compiles every
stage with `glslangValidator` across four option variants and three dimensions,
and checks the DRAWBUFFERS and `shaders.properties` metadata. `make pack`
builds `dist/Minescout Shaders.zip`, which is committed.
