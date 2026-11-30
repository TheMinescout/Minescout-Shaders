#ifndef MINESCOUT_UNIFORMS_GLSL
#define MINESCOUT_UNIFORMS_GLSL

// Samplers are declared by the library that uses them, never here: a program
// must not declare a sampler for a buffer it is currently rendering into.

uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 shadowModelView;
uniform mat4 shadowModelViewInverse;
uniform mat4 shadowProjection;
uniform mat4 shadowProjectionInverse;

uniform vec3 cameraPosition;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform vec3 shadowLightPosition;
uniform vec3 upPosition;
uniform vec3 fogColor;
uniform vec3 skyColor;
uniform float fogDensity;
uniform float fogStart;
uniform float fogEnd;
uniform int fogMode;
uniform int fogShape;

uniform float frameTimeCounter;
uniform float frameTime;
uniform int frameCounter;
uniform float viewWidth;
uniform float viewHeight;
uniform float aspectRatio;
uniform float near;
uniform float far;
uniform float eyeAltitude;
uniform float screenBrightness;

uniform int isEyeInWater;
uniform float nightVision;
uniform float blindness;
uniform float darknessFactor;

uniform int worldTime;
uniform int worldDay;
uniform float rainStrength;
uniform float wetness;
uniform float sunAngle;
uniform float shadowAngle;
uniform int moonPhase;
uniform bool hideGUI;

#endif
