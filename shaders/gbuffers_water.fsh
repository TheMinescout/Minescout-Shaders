#version 120

uniform sampler2D gtexture;

varying vec2 vTexCoord;
varying vec4 vColor;

void main() {
    gl_FragData[0] = texture2D(gtexture, vTexCoord) * vColor;
}
