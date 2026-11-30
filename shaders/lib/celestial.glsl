#ifndef MINESCOUT_CELESTIAL_GLSL
#define MINESCOUT_CELESTIAL_GLSL

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"

// Iris defines DIMENSION_OVERWORLD, DIMENSION_NETHER and DIMENSION_END.
// Everything that is not Nether or End is treated as the overworld, so a
// custom dimension still gets a sky instead of a flat colour.
#if defined(DIMENSION_NETHER) || defined(DIMENSION_END)
    #define MINESCOUT_OTHERWORLD 1
#endif

// The sun/moon/shadowLight uniforms are view-space positions of length 100.
vec3 sunDirPlayer()  { return normalize(mat3(gbufferModelViewInverse) * sunPosition); }
vec3 moonDirPlayer() { return normalize(mat3(gbufferModelViewInverse) * moonPosition); }
vec3 lightDirPlayer() { return normalize(mat3(gbufferModelViewInverse) * shadowLightPosition); }

float dayFactor() { return smoothstep(-0.12, 0.10, sunDirPlayer().y); }

vec3 directLightColor() {
#ifdef MINESCOUT_OTHERWORLD
    return vec3(1.0);
#else
    float sunH = sunDirPlayer().y;
    float day = dayFactor();
    float horizon = clamp(exp(-abs(sunH) * 9.0) * SUNSET_STRENGTH, 0.0, 1.0);

    vec3 dayCol   = vec3(1.00, 0.96, 0.90);
    vec3 duskCol  = vec3(1.00, 0.44, 0.16);
    vec3 nightCol = vec3(0.30, 0.40, 0.62);

    vec3 c = mix(nightCol, dayCol, day);
    return mix(c, duskCol, horizon * 0.85);
#endif
}

float directLightIntensity() {
#ifdef MINESCOUT_OTHERWORLD
    // Neither the Nether nor the End has a sun to cast light from.
    return 0.0;
#else
    float day = dayFactor();
    float rain = 1.0 - rainStrength * 0.75;
    return mix(0.10, 1.0, day) * rain * SUN_STRENGTH;
#endif
}

vec3 ambientLightColor() {
#ifdef MINESCOUT_OTHERWORLD
    #ifdef DIMENSION_END
        return vec3(0.20, 0.18, 0.28);
    #else
        return vec3(0.10, 0.055, 0.045);
    #endif
#else
    float day = dayFactor();
    float horizon = clamp(exp(-abs(sunDirPlayer().y) * 7.0) * SUNSET_STRENGTH, 0.0, 1.0);

    vec3 dayAmb   = vec3(0.34, 0.46, 0.66);
    vec3 nightAmb = vec3(0.070, 0.085, 0.130);
    vec3 duskAmb  = vec3(0.42, 0.28, 0.24);

    vec3 c = mix(nightAmb, dayAmb, day);
    return mix(c, duskAmb, horizon * 0.6);
#endif
}

#endif
