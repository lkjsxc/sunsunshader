#ifndef SUNSUN_UNIFORMS_GLSL
#define SUNSUN_UNIFORMS_GLSL
// Loader uniforms shared by the libraries; declared once per program.
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferProjection;
uniform mat4 gbufferModelView;
uniform float viewWidth;
uniform float viewHeight;
uniform float frameTimeCounter;
uniform vec3 sunPosition;
uniform vec3 cameraPosition;
uniform float rainStrength;
uniform float wetness;
uniform float thunderStrength;
uniform float nightVision;
uniform float screenBrightness;
uniform int worldTime;
uniform int moonPhase;
uniform float far;
uniform ivec2 eyeBrightnessSmooth;
uniform int isEyeInWater;
uniform float blindness;
uniform float darknessFactor;
#ifdef DISTANT_HORIZONS
uniform int dhRenderDistance;
#endif

// Eye light levels (block, sky) in 0..1.
vec2 ss_eye_light() {
    return clamp(vec2(eyeBrightnessSmooth) / 240.0, 0.0, 1.0);
}

// Distance in blocks where loaded terrain ends: DH's radius when present,
// so near terrain does not fade at the vanilla render distance.
float ss_terrain_limit() {
#ifdef DISTANT_HORIZONS
    return max(far, float(dhRenderDistance));
#else
    return far;
#endif
}

vec3 ss_sun_direction() {
    return normalize(mat3(gbufferModelViewInverse) * sunPosition);
}

vec3 ss_moon_direction() {
    return -ss_sun_direction();
}
#endif
