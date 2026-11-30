#version 330 compatibility

#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"
#include "/lib/varyings.glsl"

uniform sampler2D gtexture;

/* DRAWBUFFERS:0 */
void main() {
    gl_FragData[0] = texture2D(gtexture, vTexCoord) * vColor;
}
