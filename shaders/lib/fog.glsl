#ifndef MINESCOUT_FOG_GLSL
#define MINESCOUT_FOG_GLSL

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/sky.glsl"

vec3 fogTint(vec3 dir) {
#ifdef MINESCOUT_OTHERWORLD
    return fogColor * 0.8;
#else
    vec3 sky = backdrop(normalize(vec3(dir.x, max(dir.y, 0.08), dir.z)));
    return mix(fogColor * 0.7, sky, 0.6);
#endif
}

float fogAmount(float dist) {
    float density = 0.0026 * FOG_STRENGTH * (1.0 + rainStrength * 1.1);
    float d = dist * density;
    return 1.0 - exp(-d * d);
}

vec3 applyFog(vec3 color, float dist, vec3 dir) {
    if (isEyeInWater == 1) {
        float f = 1.0 - exp(-dist * 0.055 * WATER_ABSORPTION);
        vec3 waterFog = vec3(0.020, 0.085, 0.115) * (0.35 + 0.65 * dayFactor());
        return mix(color, waterFog, f);
    }
    if (isEyeInWater == 2) {
        float f = 1.0 - exp(-dist * 0.35);
        return mix(color, vec3(0.85, 0.28, 0.06), f);
    }
    return mix(color, fogTint(dir), fogAmount(dist));
}

#endif
