#ifndef MINESCOUT_SETTINGS_GLSL
#define MINESCOUT_SETTINGS_GLSL

// ---------------------------------------------------------------------------
// Every user option in the pack is declared here and nowhere else. Iris
// requires an option macro to be defined identically in every file that
// reads it, so all shaders include this file instead of declaring options.
//
// The shipped values below are the LOW profile: the Radeon 680M target.
// POTATO, MEDIUM, HIGH and ULTRA are declared in shaders.properties.
// ---------------------------------------------------------------------------

// Shadows -------------------------------------------------------------------
#define SHADOWS_ENABLED // Sample a shadow map. Off removes the shadow pass too.
const int shadowMapResolution = 1024; // [512 1024 2048 4096]
const float shadowDistance = 96.0; // [32.0 64.0 96.0 128.0 160.0 192.0 256.0]
#define SHADOW_QUALITY 2 // [1 2 3 4] 1 = 4 taps, 2 = 9, 3 = 9 wider, 4 = 25
#define SHADOW_SOFTNESS 1.0 // [0.5 1.0 1.5 2.0] Multiplier on the filter radius.
#define SHADOW_STRENGTH 1.0 // [0.0 0.25 0.5 0.75 1.0] Darkness of shadowed areas.

// Lighting ------------------------------------------------------------------
#define SUN_STRENGTH 1.0 // [0.0 0.5 1.0 1.5 2.0]
#define AMBIENT_STRENGTH 1.0 // [0.0 0.5 1.0 1.5 2.0]
#define MIN_LIGHT 0.02 // [0.0 0.02 0.05 0.1] Floor brightness in caves.
#define TORCH_STRENGTH 1.0 // [0.0 0.5 1.0 1.5 2.0]

// Atmosphere ----------------------------------------------------------------
#define SKY_QUALITY 3 // [1 2 3] 1 = gradient, 2 = sun, 3 = moon and glow
#define SKY_GLOW 1.0 // [0.0 0.5 1.0 1.5 2.0] Strength of the sun and moon halo.
#define STARS // Draw a star field at night
#define SUNSET_STRENGTH 1.0 // [0.0 0.5 1.0 1.5] Reddening around sunrise and sunset
#define FOG_STRENGTH 1.0 // [0.0 0.5 1.0 1.5 2.0]
//#define CLOUD_SHADING // Shade vanilla clouds with a directional term
#define NETHER_BRIGHTNESS 1.0 // [0.5 0.75 1.0 1.25 1.5]
#define END_BRIGHTNESS 1.0 // [0.5 0.75 1.0 1.25 1.5]

// Water ---------------------------------------------------------------------
#define WATER_WAVES // Animated wave normals on water surfaces
#define WATER_WAVE_HEIGHT 1.0 // [0.25 0.5 1.0 1.5 2.0]
#define WATER_WAVE_SPEED 1.0 // [0.0 0.5 1.0 1.5 2.0] Animation speed.
#define WATER_REFLECTION 1.0 // [0.0 0.5 1.0 1.5] How much sky water reflects.
#define WATER_ABSORPTION 1.0 // [0.0 0.5 1.0 1.5 2.0]
#define WATER_SPECULAR // Sun and moon glint on water
//#define WATER_FOAM // Shoreline foam where water is shallow
#define WATER_FOAM_STRENGTH 0.5 // [0.0 0.25 0.5 0.75 1.0]

// Image ---------------------------------------------------------------------
#define EXPOSURE 1.0 // [0.5 0.75 1.0 1.25 1.5 2.0]
#define TONEMAP 2 // [1 2 3] 1 = Reinhard, 2 = ACES, 3 = Uncharted 2
#define SATURATION 1.05 // [0.8 0.9 1.0 1.05 1.1 1.2]
#define CONTRAST 1.0 // [0.8 0.9 1.0 1.1 1.2]
#define VIGNETTE // Darken the corners of the frame
//#define DITHER // Dither the final image to hide 8-bit banding

// Effects -------------------------------------------------------------------
#define AO_QUALITY 0 // [0 1 2] 0 = off, 1 = 6 samples, 2 = 12 samples
#define AO_STRENGTH 0.5 // [0.0 0.25 0.5 0.75 1.0]
//#define FXAA // Edge-aware anti-aliasing in the final pass
#define BLOOM_QUALITY 0 // [0 1 2] 0 = off, 1 = one ring, 2 = two rings
#define BLOOM_STRENGTH 0.2 // [0.0 0.1 0.2 0.3 0.4 0.5]
#define BLOOM_THRESHOLD 0.7 // [0.5 0.6 0.7 0.8 0.9]

#endif
