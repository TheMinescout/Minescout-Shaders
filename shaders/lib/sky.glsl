#ifndef MINESCOUT_SKY_GLSL
#define MINESCOUT_SKY_GLSL

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/celestial.glsl"

float starField(vec3 dir) {
    vec2 uv = vec2(atan(dir.z, dir.x) * 0.15915494,
                   asin(clamp(dir.y, -1.0, 1.0)) * 0.31830989);
    uv *= 240.0;

    vec2 cell = floor(uv);
    vec2 f = fract(uv) - 0.5;
    float h = hash12(cell);
    float twinkle = 0.65 + 0.35 * sin(frameTimeCounter * 1.7 + h * 60.0);
    float star = step(0.9962, h) * smoothstep(0.45, 0.0, length(f)) * twinkle;
    return star * smoothstep(-0.05, 0.25, dir.y);
}

// Values are kept deliberately low: ACES compresses highlights hard, so a
// brighter sky would flatten the zenith-to-horizon gradient into one tone.
vec3 skyRadiance(vec3 dir) {
    float sunH = sunDirPlayer().y;
    float day = dayFactor();
    float twilight = clamp(exp(-abs(sunH) * 9.0) * SUNSET_STRENGTH, 0.0, 1.0);

    vec3 zenith  = mix(vec3(0.004, 0.007, 0.018), vec3(0.055, 0.135, 0.330), day);
    vec3 horizon = mix(vec3(0.012, 0.018, 0.035), vec3(0.330, 0.430, 0.560), day);
#if SKY_QUALITY >= 2
    horizon = mix(horizon, vec3(0.560, 0.240, 0.100), twilight * 0.8);
#endif

    float up = clamp(dir.y, 0.0, 1.0);
    vec3 col = mix(horizon, zenith, pow(up, 0.45));

#if SKY_QUALITY >= 2
    vec3 sunDir = sunDirPlayer();
    float sunDot = max(dot(dir, sunDir), 0.0);
    col += vec3(1.00, 0.72, 0.42) * pow(sunDot, 48.0) * 0.28 * day * SKY_GLOW;
    col += vec3(1.00, 0.50, 0.22) * pow(sunDot, 6.0) * 0.11 * twilight * SKY_GLOW;
    col += vec3(1.00, 0.94, 0.82) * smoothstep(0.99955, 0.99985, sunDot) * 12.0 * day;
#endif

#if SKY_QUALITY >= 3
    vec3 moonDir = moonDirPlayer();
    float moonDot = max(dot(dir, moonDir), 0.0);
    col += vec3(0.72, 0.78, 0.95) * smoothstep(0.99935, 0.99975, moonDot) * 1.4 * (1.0 - day);
#endif

    col *= 1.0 - rainStrength * 0.35;

#ifdef STARS
    col += vec3(0.85, 0.90, 1.00) * starField(dir) * (1.0 - day) * (1.0 - twilight);
#endif

    return col;
}

// Anything that is not overworld sky is a flat fog colour.
vec3 backdrop(vec3 dir) {
#ifdef MINESCOUT_OTHERWORLD
    return fogColor * 0.55;
#else
    return skyRadiance(dir);
#endif
}

#endif
