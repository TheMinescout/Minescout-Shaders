#ifndef MINESCOUT_SHADOW_GLSL
#define MINESCOUT_SHADOW_GLSL

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/space.glsl"

// Iris disables the shadow pass when no program declares a shadow sampler.
// Compiling this library out for POTATO therefore removes the pass itself,
// not just the per-fragment lookups.
#ifdef SHADOWS_ENABLED

uniform sampler2D shadowtex0;

#if SHADOW_QUALITY == 1
    #define SHADOW_TAPS 2
    #define SHADOW_RADIUS 0.5
#elif SHADOW_QUALITY == 2
    #define SHADOW_TAPS 3
    #define SHADOW_RADIUS 1.0
#elif SHADOW_QUALITY == 3
    #define SHADOW_TAPS 3
    #define SHADOW_RADIUS 1.7
#else
    #define SHADOW_TAPS 5
    #define SHADOW_RADIUS 2.4
#endif

// playerNormal must be a unit vector in player space.
float getShadow(vec3 playerPos, vec3 playerNormal) {
    // Offsetting along the normal removes most acne without a large depth bias.
    playerPos += playerNormal * 0.06;

    vec3 sp = playerToShadowScreen(playerPos);
    if (sp.z <= 0.0 || sp.z >= 1.0) return 1.0;
    if (sp.x <= 0.0 || sp.x >= 1.0 || sp.y <= 0.0 || sp.y >= 1.0) return 1.0;

    const float bias = 0.0006;
    float radius = SHADOW_RADIUS * SHADOW_SOFTNESS / float(shadowMapResolution);
    float center = (float(SHADOW_TAPS) - 1.0) * 0.5;
    float sum = 0.0;

    for (int i = 0; i < SHADOW_TAPS; i++) {
        for (int j = 0; j < SHADOW_TAPS; j++) {
            vec2 offset = (vec2(float(i), float(j)) - center) * radius;
            float d = texture2D(shadowtex0, sp.xy + offset).r;
            sum += step(sp.z - bias, d);
        }
    }
    float shadow = sum / float(SHADOW_TAPS * SHADOW_TAPS);

    // Fade to fully lit at the edge of the shadow volume instead of a hard cut.
    float fade = 1.0 - smoothstep(shadowDistance * 0.82, shadowDistance, length(playerPos));
    return mix(1.0, shadow, fade);
}

#endif

#endif
