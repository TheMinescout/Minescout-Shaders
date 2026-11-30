#ifndef MINESCOUT_VERTEX_GLSL
#define MINESCOUT_VERTEX_GLSL

// Requires settings/uniforms/varyings to be included first.
void setupVertex() {
    gl_Position = ftransform();
    vTexCoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).st;
    vLightCoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    vColor = gl_Color;

    vec3 n = gl_Normal;
    vNormal = (length(n) > 1e-5) ? normalize(gl_NormalMatrix * n) : vec3(0.0, 1.0, 0.0);

    vViewPos = (gl_ModelViewMatrix * gl_Vertex).xyz;
    vPlayerPos = (gbufferModelViewInverse * vec4(vViewPos, 1.0)).xyz;
}

// For geometry without meaningful normals (particles, lines, overlays).
void setupVertexNoNormal() {
    gl_Position = ftransform();
    vTexCoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).st;
    vLightCoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    vColor = gl_Color;
    vNormal = vec3(0.0, 1.0, 0.0);
    vViewPos = (gl_ModelViewMatrix * gl_Vertex).xyz;
    vPlayerPos = (gbufferModelViewInverse * vec4(vViewPos, 1.0)).xyz;
}

#endif
