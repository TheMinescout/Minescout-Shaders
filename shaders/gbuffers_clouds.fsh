#version 330 compatibility

#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"
#include "/lib/varyings.glsl"
#include "/lib/space.glsl"
#include "/lib/lighting.glsl"

uniform sampler2D gtexture;

/* DRAWBUFFERS:0 */
void main() {
    vec4 albedo = texture2D(gtexture, vTexCoord) * vColor;
#ifdef CLOUD_SHADING
    vec3 normal = normalize(mat3(gbufferModelViewInverse) * vNormal);
    gl_FragData[0] = vec4(shadeClouds(albedo.rgb, normal, vLightCoord), albedo.a);
#else
    gl_FragData[0] = vec4(shadeSkyLit(albedo.rgb, 1.0), albedo.a);
#endif
}
