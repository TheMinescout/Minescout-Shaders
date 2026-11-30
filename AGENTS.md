# Repository notes

Iris shader pack. Pure GLSL — no Java, no Gradle, no build step other than
zipping `shaders/`.

## Commands

```
make check   # required before every commit
make pack    # -> dist/Minescout Shaders.zip (committed)
```

`make check` runs `tools/validate.py`, which needs `glslangValidator`
(`apt-get install -y glslang-tools`). It expands `#include`, compiles every
stage across four option variants and three dimensions, and validates
`DRAWBUFFERS` and `shaders.properties`.

## CI

`validate.yml` runs on every push and pull request: it rebuilds
`dist/Minescout Shaders.zip`, runs `make check`, and uploads the archive as an
artifact. The archive is committed, so `make check` compares it with `shaders/`
and fails when it is stale. Run `make pack` before committing.

`pack.yml` saves you that step on a pull request: when the committed archive is
out of date it rebuilds and commits it to the branch, then stops, because the
next run finds nothing to do. Forks cannot be pushed to with the default token,
so there the stale archive shows up as a warning on the validate run and the
uploaded artifact is the one to use.

`release.yml` fires on a `v*` tag, rebuilds the pack and attaches
`dist/Minescout Shaders.zip` to a release. That attachment is the file people
install: the repository's own *Download ZIP* unpacks one directory too deep for
Iris and carries docs, tools and harness.

Both workflows ignore `dist/**`: a push made with `GITHUB_TOKEN` cannot start
runs of its own, so watching that path would only queue runs that wait for
approval.

## Conventions that will bite you

- Every program starts with `#version 330 compatibility`. Legacy attributes
  (`gl_Vertex`, `gl_Color`, `gl_MultiTexCoord0/1`, `ftransform`) are used
  deliberately: Iris's patcher supports the compatibility profile best.
- The one exception is `gbuffers_line`, which must not exist at all. Iris wraps
  that program in a generated core-profile wrapper, so a `compatibility` shader
  there fails with `the compatibility profile is not supported` and takes the
  whole pack down. Leave it to Iris's internal line renderer.
- Iris 1.11.7 on MC 26.3 defines no `DIMENSION_*` macros. Dimension-specific
  code comes from `shaders/world-1/` (Nether) and `shaders/world1/` (End), and
  those folders **replace the whole pipeline**, they do not patch single
  programs: a folder holding only `final.fsh` leaves the Nether with no
  gbuffers at all and the world renders as empty fog. Both folders therefore
  mirror every root program, both stages, with `MINESCOUT_NETHER` /
  `MINESCOUT_END` (and `MINESCOUT_OTHERWORLD`) defined at the top. Never edit
  them: run `python3 tools/sync_dimensions.py`, and CI fails on stale copies.
- Vertex shaders `#define MC_VSH` before including `lib/varyings.glsl`. That
  file switches between `out` and `in` based on the macro, so both stages
  always agree on the varying list.
- **All** user options are declared in `shaders/lib/settings.glsl` and nowhere
  else. Iris requires an option macro to be defined identically in every file
  that reads it, so duplicating a declaration breaks the settings screen.
- A library declares only the samplers it uses. Never declare a sampler for a
  buffer a program writes to (`shadow.fsh` must not include `lib/shadow.glsl`).
- `gbuffers_*.fsh` use `gl_FragData[0]` plus `/* DRAWBUFFERS:0 */`.
  `final.fsh` writes `gl_FragColor` and has no `DRAWBUFFERS` (backbuffer).
- Alpha test is automatic in legacy mode; `shadow.fsh` discards manually
  because it is depth-only.

## Coordinate spaces (the usual source of bugs)

- `sunPosition`, `moonPosition`, `shadowLightPosition` are **view space**,
  length 100. `lib/celestial.glsl` converts them to player space.
- `gbufferModelViewInverse * vec4(viewPos, 1.0)` gives player space.
- Shadow lookup is `shadowProjection * (shadowModelView * vec4(playerPos, 1))`,
  then `* 0.5 + 0.5`.
- The lightmap coordinate encodes light level `L` as `(L * 16 + 8) / 256`;
  `lib/lightmap.glsl` inverts it.

## Architecture

`shadow -> gbuffers_* -> final`. No deferred, no composite: one `colortex0`,
one depth buffer, one shadow map. The target GPU is bandwidth-limited, so adding
a full-resolution buffer is a significant decision. See
`docs/ARCHITECTURE.md`.

## Verified in game

Run in Minecraft 26.3 / Iris 1.11.7+mc26.3 / Sodium 0.9.2 on 30 Nov 2026, using
the checklist in `docs/TESTING.md`; `harness/AGENTS.md` has the recipe for
building that client from nothing. Five defects have been found and fixed:
`tests.md` has the evidence and screenshots for each. All three dimensions now
render terrain, sky and water correctly. What the runs could not settle is frame
rate, because they used llvmpipe rather than the target GPU.

Iterating in game: the pack zip is read when the pipeline is built, so replacing
it and applying the same pack name changes nothing. Switch packs, or press `K`
twice. Every dimension change also rebuilds the pipeline, so a teleport is the
cheapest way to pick up a new build.
