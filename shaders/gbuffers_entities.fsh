#version 330 compatibility

#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"
#include "/lib/varyings.glsl"
#include "/lib/space.glsl"
#include "/lib/lighting.glsl"

uniform sampler2D gtexture;
uniform vec4 entityColor;

/* DRAWBUFFERS:0 */
void main() {
    vec4 albedo = texture2D(gtexture, vTexCoord) * vColor;
    albedo.rgb = mix(albedo.rgb, entityColor.rgb, entityColor.a);
    vec3 normal = normalize(mat3(gbufferModelViewInverse) * vNormal);
    gl_FragData[0] = vec4(shadeSurface(albedo.rgb, normal, vPlayerPos, vLightCoord, 1.0), albedo.a);
}
