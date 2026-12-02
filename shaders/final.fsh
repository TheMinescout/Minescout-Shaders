#version 330 compatibility

#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"
#include "/lib/space.glsl"
#include "/lib/sky.glsl"
#include "/lib/fog.glsl"
#include "/lib/tonemap.glsl"

uniform sampler2D colortex0;
uniform sampler2D depthtex0;

vec3 sceneColor(vec2 uv) {
    vec3 color = texture2D(colortex0, uv).rgb;
    float depth = texture2D(depthtex0, uv).r;

    vec3 viewPos = screenToView(uv, depth);
    vec3 dir = viewDirToPlayer(normalize(viewPos));

    if (depth >= 1.0) {
        // Nothing was drawn here, so this is sky. Underwater the water fog
        // still has to be applied, otherwise the surface reads as open air.
        if (isEyeInWater == 1 || isEyeInWater == 2) {
            color = applyFog(vec3(0.0), 1000.0, dir);
        } else {
            color = backdrop(dir);
        }
    } else {
        color = applyFog(color, length(viewPos), dir);
    }

    return color;
}

#if AO_QUALITY > 0
#if AO_QUALITY == 1
#define AO_SAMPLES 6
#else
#define AO_SAMPLES 12
#endif

// Depth-only ambient occlusion: no normals or extra buffers. Samples that sit
// behind the current surface, within a small world-space radius, occlude it.
float ambientOcclusion(vec2 uv, float depth) {
    vec3 viewPos = screenToView(uv, depth);
    const float radius = 0.75;
    const float bias = 0.02;
    float rot = ign(gl_FragCoord.xy) * TAU;
    vec2 projScale = vec2(gbufferProjection[0][0], gbufferProjection[1][1]) * 0.5;
    float occl = 0.0;

    for (int i = 0; i < AO_SAMPLES; i++) {
        float a = rot + float(i) * (TAU / float(AO_SAMPLES));
        vec2 dir = vec2(cos(a), sin(a));
        vec2 offset = dir * projScale * (radius / max(-viewPos.z, 0.1));
        vec2 suv = clamp(uv + offset, vec2(0.0), vec2(1.0));
        float sd = texture2D(depthtex0, suv).r;
        if (sd >= 1.0) continue;

        vec3 sv = screenToView(suv, sd);
        float dz = sv.z - viewPos.z;
        float range = smoothstep(0.0, 1.0, radius / max(abs(dz), 1e-4));
        occl += (dz > bias ? 1.0 : 0.0) * range;
    }

    return clamp(1.0 - (occl / float(AO_SAMPLES)) * AO_STRENGTH, 0.0, 1.0);
}
#endif

#ifdef FXAA
// Simplified FXAA 3.11: five luma taps to find the edge, then two colour taps
// along it. Runs on the composed scene so the analytic sky is included.
vec3 applyFXAA(vec2 uv, vec3 center, float depth) {
    if (depth >= 1.0) return center;

    vec2 rcp = vec2(1.0 / viewWidth, 1.0 / viewHeight);
    float lM = luminance(center);
    float lNW = luminance(sceneColor(uv + vec2(-1.0, -1.0) * rcp));
    float lNE = luminance(sceneColor(uv + vec2( 1.0, -1.0) * rcp));
    float lSW = luminance(sceneColor(uv + vec2(-1.0,  1.0) * rcp));
    float lSE = luminance(sceneColor(uv + vec2( 1.0,  1.0) * rcp));

    float lMin = min(lM, min(min(lNW, lNE), min(lSW, lSE)));
    float lMax = max(lM, max(max(lNW, lNE), max(lSW, lSE)));
    if (lMax - lMin < max(0.05, lMax * 0.125)) return center;

    vec2 dir = vec2(-((lNW + lNE) - (lSW + lSE)),
                     ((lNW + lSW) - (lNE + lSE)));
    float dirReduce = max((lNW + lNE + lSW + lSE) * 0.25 * 0.125, 1.0 / 128.0);
    float rcpDirMin = 1.0 / (min(abs(dir.x), abs(dir.y)) + dirReduce);
    dir = clamp(dir * rcpDirMin, vec2(-8.0), vec2(8.0)) * rcp;

    vec3 rgbA = 0.5 * (sceneColor(uv + dir * (1.0 / 3.0 - 0.5)) +
                       sceneColor(uv + dir * (2.0 / 3.0 - 0.5)));
    vec3 rgbB = rgbA * 0.5 + 0.25 * (sceneColor(uv + dir * -0.5) +
                                     sceneColor(uv + dir * 0.5));

    float lB = luminance(rgbB);
    return (lB < lMin || lB > lMax) ? rgbA : rgbB;
}
#endif

#if BLOOM_QUALITY > 0
// Single-pass glow: one ring of eight taps, or two rings for the higher tier.
vec3 bloom(vec2 uv) {
    vec2 rcp = vec2(1.0 / viewWidth, 1.0 / viewHeight);
    float rot = ign(gl_FragCoord.xy) * TAU;
    const int N = 8;
    vec3 sum = vec3(0.0);

    for (int i = 0; i < N; i++) {
        float a = rot + float(i) * (TAU / float(N));
        vec2 o = vec2(cos(a), sin(a)) * 6.0 * rcp;
        vec3 c = texture2D(colortex0, clamp(uv + o, vec2(0.0), vec2(1.0))).rgb;
        sum += max(c - vec3(BLOOM_THRESHOLD), 0.0);
    }

#if BLOOM_QUALITY == 2
    for (int i = 0; i < N; i++) {
        float a = rot + float(i) * (TAU / float(N)) + 0.3927;
        vec2 o = vec2(cos(a), sin(a)) * 12.0 * rcp;
        vec3 c = texture2D(colortex0, clamp(uv + o, vec2(0.0), vec2(1.0))).rgb;
        sum += max(c - vec3(BLOOM_THRESHOLD), 0.0);
    }
    sum /= float(N * 2);
#else
    sum /= float(N);
#endif

    return sum * BLOOM_STRENGTH;
}
#endif

void main() {
    vec2 uv = gl_FragCoord.xy / vec2(viewWidth, viewHeight);
    float depth = texture2D(depthtex0, uv).r;
    vec3 color = sceneColor(uv);

#ifdef FXAA
    color = applyFXAA(uv, color, depth);
#endif

#if AO_QUALITY > 0
    if (depth < 1.0) {
        color *= ambientOcclusion(uv, depth);
    }
#endif

#if BLOOM_QUALITY > 0
    color += bloom(uv);
#endif

    gl_FragColor = vec4(applyPost(color, uv), 1.0);
}
