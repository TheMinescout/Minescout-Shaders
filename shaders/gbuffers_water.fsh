#version 330 compatibility

#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"
#include "/lib/varyings.glsl"
#include "/lib/space.glsl"
#include "/lib/water.glsl"

uniform sampler2D gtexture;

/* DRAWBUFFERS:0 */
void main() {
    vec2 uv = gl_FragCoord.xy / vec2(viewWidth, viewHeight);
    vec4 albedo = texture2D(gtexture, vTexCoord) * vColor;
    gl_FragData[0] = shadeWater(albedo, vNormal, vPlayerPos, vViewPos, vLightCoord, uv);
}
