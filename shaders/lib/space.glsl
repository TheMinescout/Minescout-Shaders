#ifndef MINESCOUT_SPACE_GLSL
#define MINESCOUT_SPACE_GLSL

vec3 viewToPlayer(vec3 viewPos) {
    return (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
}

vec3 playerToView(vec3 playerPos) {
    return (gbufferModelView * vec4(playerPos, 1.0)).xyz;
}

vec3 viewDirToPlayer(vec3 viewDir) {
    return mat3(gbufferModelViewInverse) * viewDir;
}

vec3 playerDirToView(vec3 playerDir) {
    return mat3(gbufferModelView) * playerDir;
}

// Window-space depth to distance along the view axis.
float linearDepth(float depth) {
    vec4 view = gbufferProjectionInverse * vec4(0.0, 0.0, depth * 2.0 - 1.0, 1.0);
    return -view.z / view.w;
}

vec3 screenToView(vec2 uv, float depth) {
    vec4 clip = vec4(uv * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
    vec4 view = gbufferProjectionInverse * clip;
    return view.xyz / view.w;
}

vec3 screenToPlayer(vec2 uv, float depth) {
    return viewToPlayer(screenToView(uv, depth));
}

// Player space to shadow screen space, all three axes in 0..1.
vec3 playerToShadowScreen(vec3 playerPos) {
    vec4 clip = shadowProjection * (shadowModelView * vec4(playerPos, 1.0));
    return clip.xyz / clip.w * 0.5 + 0.5;
}

#endif
