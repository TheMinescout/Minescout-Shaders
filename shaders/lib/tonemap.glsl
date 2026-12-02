#ifndef MINESCOUT_TONEMAP_GLSL
#define MINESCOUT_TONEMAP_GLSL

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"

vec3 tonemapReinhard(vec3 c) {
    return c / (1.0 + c);
}

vec3 tonemapACES(vec3 x) {
    const float a = 2.51, b = 0.03, c = 2.43, d = 0.59, e = 0.14;
    return clamp((x * (a * x + b)) / (x * (c * x + d) + e), 0.0, 1.0);
}

vec3 uncharted2Curve(vec3 x) {
    const float A = 0.15, B = 0.50, C = 0.10, D = 0.20, E = 0.02, F = 0.30;
    return ((x * (A * x + C * B) + D * E) / (x * (A * x + B) + D * F)) - E / F;
}

vec3 tonemapUncharted2(vec3 c) {
    const float W = 11.2;
    return clamp(uncharted2Curve(c * 2.0) / uncharted2Curve(vec3(W)), 0.0, 1.0);
}

vec3 tonemap(vec3 c) {
#if TONEMAP == 1
    return tonemapReinhard(c);
#elif TONEMAP == 3
    return tonemapUncharted2(c);
#else
    return tonemapACES(c);
#endif
}

vec3 applyPost(vec3 c, vec2 uv) {
    c *= EXPOSURE * 1.15;

    if (nightVision > 0.0) c = mix(c, c * 2.2 + 0.04, nightVision);
    if (blindness > 0.0) c = mix(c, vec3(luminance(c) * 0.35), blindness * 0.7);
    c *= 1.0 - darknessFactor * 0.85;

    c = tonemap(c);

    float l = luminance(c);
    c = mix(vec3(l), c, SATURATION);
    c = (c - 0.5) * CONTRAST + 0.5;

#ifdef VIGNETTE
    vec2 p = uv * 2.0 - 1.0;
    c *= clamp(1.0 - 0.28 * dot(p, p), 0.0, 1.0);
#endif

#ifdef DITHER
    c += (ign(gl_FragCoord.xy) - 0.5) / 255.0;
#endif

    return clamp(c, 0.0, 1.0);
}

#endif
