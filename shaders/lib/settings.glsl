#ifndef MINESCOUT_SETTINGS_GLSL
#define MINESCOUT_SETTINGS_GLSL

// ---------------------------------------------------------------------------
// Every user option in the pack is declared here and nowhere else. Iris
// requires an option macro to be defined identically in every file that
// reads it, so all shaders include this file instead of declaring options.
// ---------------------------------------------------------------------------

// Shadows -------------------------------------------------------------------
const int shadowMapResolution = 1024; // [512 1024 2048]
const float shadowDistance = 96.0; // [64.0 96.0 128.0 160.0]
#define SHADOW_QUALITY 2 // [1 2 3] Filter width. 1 is cheapest, 3 is softest.
#define SHADOW_SOFTNESS 1.0 // [0.5 1.0 1.5 2.0] Multiplier on the filter radius.

// Lighting ------------------------------------------------------------------
#define SUN_STRENGTH 1.0 // [0.0 0.5 1.0 1.5 2.0]
#define AMBIENT_STRENGTH 1.0 // [0.0 0.5 1.0 1.5 2.0]
#define MIN_LIGHT 0.02 // [0.0 0.02 0.05 0.1]
#define TORCH_STRENGTH 1.0 // [0.0 0.5 1.0 1.5 2.0]

// Atmosphere ----------------------------------------------------------------
#define STARS // Draw a star field at night
#define FOG_STRENGTH 1.0 // [0.0 0.5 1.0 1.5 2.0]
#define SUNSET_STRENGTH 1.0 // [0.0 0.5 1.0 1.5] Reddening around sunrise and sunset

// Water ---------------------------------------------------------------------
#define WATER_WAVES // Animated wave normals on water surfaces
#define WATER_WAVE_HEIGHT 1.0 // [0.25 0.5 1.0 1.5 2.0]
#define WATER_REFLECTION 1.0 // [0.0 0.5 1.0 1.5]
#define WATER_ABSORPTION 1.0 // [0.0 0.5 1.0 1.5 2.0]

// Image ---------------------------------------------------------------------
#define EXPOSURE 1.0 // [0.5 0.75 1.0 1.25 1.5 2.0]
#define TONEMAP 2 // [1 2 3] 1 = Reinhard, 2 = ACES, 3 = Uncharted 2
#define SATURATION 1.05 // [0.8 0.9 1.0 1.05 1.1 1.2]
#define VIGNETTE // Darken the corners of the frame

#endif
