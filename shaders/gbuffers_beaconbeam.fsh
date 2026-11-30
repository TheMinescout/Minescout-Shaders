#version 330 compatibility

#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"
#include "/lib/varyings.glsl"

uniform sampler2D gtexture;

/* DRAWBUFFERS:0 */
void main() {
    vec4 albedo = texture2D(gtexture, vTexCoord) * vColor;
    gl_FragData[0] = vec4(albedo.rgb * 1.6, albedo.a);
}
