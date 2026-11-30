#version 330 compatibility

// Iris 1.11.7 on MC 26.3 defines no DIMENSION_* macros, so the Nether is
// identified by folder rather than by macro. Keep in sync with final.fsh.
#define MINESCOUT_OTHERWORLD 1

#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"
#include "/lib/space.glsl"
#include "/lib/sky.glsl"
#include "/lib/fog.glsl"
#include "/lib/tonemap.glsl"

uniform sampler2D colortex0;
uniform sampler2D depthtex0;

void main() {
    vec2 uv = gl_FragCoord.xy / vec2(viewWidth, viewHeight);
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

    gl_FragColor = vec4(applyPost(color, uv), 1.0);
}
