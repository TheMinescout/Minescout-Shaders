#ifndef MINESCOUT_LIGHTING_GLSL
#define MINESCOUT_LIGHTING_GLSL

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/space.glsl"
#include "/lib/celestial.glsl"
#include "/lib/shadow.glsl"
#include "/lib/lightmap.glsl"

// Lit colour for an opaque surface. normal is a player-space unit vector.
// ao is 0..1 and reserved for future screen-space occlusion.
vec3 shadeSurface(vec3 albedo, vec3 normal, vec3 playerPos, vec2 lmCoord, float ao) {
    vec2 lm = getLightLevels(lmCoord);

#ifdef MINESCOUT_OTHERWORLD
    // Neither the Nether nor the End has skylight, so lm.y is always 0 there and
    // scaling by it would leave only MIN_LIGHT. Vanilla lights both dimensions
    // with a flat ambient instead, so the ambient term ignores the lightmap.
    vec3 ambient = ambientLightColor() * AMBIENT_STRENGTH * ao + vec3(MIN_LIGHT);
#else
    vec3 ambient = ambientLightColor() * (lm.y * AMBIENT_STRENGTH) * ao + vec3(MIN_LIGHT);
#endif
    vec3 torch = vec3(1.0, 0.62, 0.34) * (lm.x * lm.x * 1.4 * TORCH_STRENGTH);

    vec3 direct = vec3(0.0);
#ifndef MINESCOUT_OTHERWORLD
    // No sun in the Nether or the End, so the shadow map is not sampled there.
    #ifdef SHADOWS_ENABLED
        float shadow = getShadow(playerPos, normal);
        shadow = mix(1.0, shadow, SHADOW_STRENGTH);
    #else
        float shadow = 1.0;
    #endif
    float ndl = max(dot(normal, lightDirPlayer()), 0.0);
    float sunVis = shadow * ndl * smoothstep(0.0, 0.35, lm.y);
    direct = directLightColor() * (sunVis * directLightIntensity());
#endif

    return albedo * (ambient + torch + direct);
}

// Cheap sky-only light for geometry that carries no useful lightmap.
vec3 shadeSkyLit(vec3 albedo, float ao) {
    vec3 ambient = ambientLightColor() * (0.9 * AMBIENT_STRENGTH) * ao;
    vec3 direct = directLightColor() * (0.35 * directLightIntensity());
    return albedo * (ambient + direct);
}

// Vanilla clouds have normals but no useful lightmap, so shade them with the
// same sun direction as terrain and a little lightmap fill.
vec3 shadeClouds(vec3 albedo, vec3 normal, vec2 lmCoord) {
    vec3 lmColor = getLightmapColor(lmCoord);
    vec3 ambient = ambientLightColor() * (0.75 * AMBIENT_STRENGTH);
    float ndl = max(dot(normal, lightDirPlayer()), 0.0);
    vec3 direct = directLightColor() * (ndl * directLightIntensity() * 0.8);
    return albedo * (ambient + direct + lmColor * 0.15 + vec3(MIN_LIGHT));
}

// For geometry whose normals cannot be trusted (hand, particles) the vanilla
// lightmap is a better light source than a directional model, because it
// already encodes day/night brightness and torch colour.
vec3 shadeLightmapped(vec3 albedo, vec2 lmCoord) {
    vec3 lmColor = getLightmapColor(lmCoord);
    vec3 fill = directLightColor() * (0.10 * directLightIntensity());
    return albedo * (lmColor * (0.55 + 0.45 * AMBIENT_STRENGTH) + fill + vec3(MIN_LIGHT));
}

#endif
