#ifndef MINESCOUT_VARYINGS_GLSL
#define MINESCOUT_VARYINGS_GLSL

// A vertex shader defines MC_VSH before including this file, so the same
// declaration list becomes `out` in the vertex stage and `in` in the
// fragment stage. Both stages therefore always agree on names and types.

#ifdef MC_VSH
    #define MC_VARY out
#else
    #define MC_VARY in
#endif

MC_VARY vec2 vTexCoord;
MC_VARY vec2 vLightCoord;
MC_VARY vec4 vColor;
MC_VARY vec3 vNormal;
MC_VARY vec3 vViewPos;
MC_VARY vec3 vPlayerPos;

#endif
