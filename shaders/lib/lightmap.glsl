#ifndef MINESCOUT_LIGHTMAP_GLSL
#define MINESCOUT_LIGHTMAP_GLSL

#include "/lib/common.glsl"

uniform sampler2D lightmap;

// Iris maps light level L to the texture coordinate (L * 16 + 8) / 256, so
// inverting that recovers the raw 0..15 level. This is time-of-day independent,
// which is what we want: the lightmap tells us exposure, not brightness.
float lightLevel(float coord) {
    return clamp((coord * 256.0 - 8.0) / 16.0, 0.0, 15.0) / 15.0;
}

// x = block light, y = sky light, both 0..1.
vec2 getLightLevels(vec2 lmCoord) {
    vec2 c = clamp(lmCoord, 0.0, 1.0);
    return vec2(lightLevel(c.x), lightLevel(c.y));
}

vec3 getLightmapColor(vec2 lmCoord) {
    return texture2D(lightmap, clamp(lmCoord, 0.0, 1.0)).rgb;
}

#endif
