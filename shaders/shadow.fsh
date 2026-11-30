#version 330 compatibility

#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"
#include "/lib/varyings.glsl"

uniform sampler2D gtexture;

void main() {
    // Depth-only pass: the alpha test is the only reason this stage exists,
    // because cutout foliage must not cast a full-quad shadow.
    vec4 albedo = texture2D(gtexture, vTexCoord) * vColor;
    if (albedo.a < 0.1) discard;
}
