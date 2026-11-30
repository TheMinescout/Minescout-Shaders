#version 330 compatibility

#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"
#include "/lib/varyings.glsl"

/* DRAWBUFFERS:0 */
void main() {
    gl_FragData[0] = vColor;
}
