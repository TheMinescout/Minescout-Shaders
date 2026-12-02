#ifndef MINESCOUT_WATER_GLSL
#define MINESCOUT_WATER_GLSL

#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/space.glsl"
#include "/lib/lighting.glsl"
#include "/lib/sky.glsl"

uniform sampler2D depthtex1;

// Gradient of a small sum of directional sine waves. Player space, Y up.
vec3 waveNormal(vec3 worldPos, float t) {
    vec2 d1 = normalize(vec2( 1.00, 0.35));
    vec2 d2 = normalize(vec2(-0.55, 1.00));
    vec2 d3 = normalize(vec2( 0.25, -1.00));

    float k1 = 1.05, k2 = 1.90, k3 = 3.10;
    float a1 = 0.055, a2 = 0.030, a3 = 0.014;

    float p1 = dot(worldPos.xz, d1) * k1 + t * 1.30;
    float p2 = dot(worldPos.xz, d2) * k2 + t * 1.85;
    float p3 = dot(worldPos.xz, d3) * k3 + t * 2.60;

    // At grazing angles one pixel spans several wavelengths, so each wave is
    // faded out once its wavelength drops below the pixel footprint. This is
    // the cheap stand-in for a mipmapped normal map: three exp() per water
    // fragment, and the detail that survives is the detail that can be seen.
    float dist = length(worldPos - cameraPosition);
    float l1 = exp(-k1 * dist * 0.020);
    float l2 = exp(-k2 * dist * 0.020);
    float l3 = exp(-k3 * dist * 0.020);

    vec2 grad = d1 * cos(p1) * a1 * k1 * l1
              + d2 * cos(p2) * a2 * k2 * l2
              + d3 * cos(p3) * a3 * k3 * l3;

    grad *= WATER_WAVE_HEIGHT;
    return normalize(vec3(-grad.x, 1.0, -grad.y));
}

vec4 shadeWater(vec4 albedo, vec3 normalView, vec3 playerPos, vec3 viewPos, vec2 lmCoord, vec2 uv) {
    vec3 worldPos = playerPos + cameraPosition;

#ifdef WATER_WAVES
    vec3 normal = waveNormal(worldPos, frameTimeCounter * WATER_WAVE_SPEED);
#else
    vec3 normal = normalize(mat3(gbufferModelViewInverse) * normalView);
#endif

    vec3 V = normalize(-viewPos);
    vec3 Nv = normalize(mat3(gbufferModelView) * normal);

    // depthtex1 holds opaque geometry only, so the gap between it and this
    // fragment is how much water the light has travelled through.
    float bottomDepth = texture2D(depthtex1, uv).r;
    vec3 geomNormal = normalize(mat3(gbufferModelViewInverse) * normalView);
    float topness = smoothstep(0.55, 0.95, geomNormal.y);
    float thickness = mix(1.5, max(linearDepth(bottomDepth) - linearDepth(gl_FragCoord.z), 0.0), topness);

    vec3 base = shadeSurface(albedo.rgb, normal, playerPos, lmCoord, 1.0);

    vec3 reflection = vec3(0.0);
    float fresnel = 0.0;
    if (WATER_REFLECTION > 0.0) {
        vec3 R = reflect(-V, Nv);
        reflection = backdrop(normalize(mat3(gbufferModelViewInverse) * R));
        fresnel = (0.02 + 0.98 * pow(1.0 - max(dot(Nv, V), 0.0), 5.0)) * WATER_REFLECTION;
    }

    vec3 absorb = max(exp(-thickness * vec3(0.45, 0.22, 0.16) * WATER_ABSORPTION), vec3(0.10));
    base *= absorb;

    vec3 col = mix(base, reflection, clamp(fresnel, 0.0, 0.95));

#ifdef WATER_SPECULAR
    vec3 L = lightDirPlayer();
    vec3 H = normalize(L + normalize(-playerPos) + vec3(1e-5));
    float spec = pow(max(dot(normal, H), 0.0), 220.0);
    col += directLightColor() * (spec * directLightIntensity() * 1.5);
#endif

#ifdef WATER_FOAM
    float shore = (1.0 - smoothstep(0.15, 1.2, thickness)) * smoothstep(0.2, 0.9, geomNormal.y);
    col = mix(col, vec3(0.82, 0.90, 0.92), shore * WATER_FOAM_STRENGTH * 0.45);
#endif

    // Vanilla water alpha varies between versions and resource packs, so
    // clamp it into a range that always reads as translucent water.
    float alpha = clamp(albedo.a, 0.30, 0.80);
    return vec4(col, alpha);
}

#endif
