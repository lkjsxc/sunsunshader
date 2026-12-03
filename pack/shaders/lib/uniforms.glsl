#ifndef SUNSUN_UNIFORMS_GLSL
#define SUNSUN_UNIFORMS_GLSL
// Loader uniforms shared by the libraries; declared once per program.
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjectionInverse;
uniform vec3 sunPosition;
uniform vec3 cameraPosition;
uniform float rainStrength;
uniform float wetness;
uniform float thunderStrength;
uniform float nightVision;
uniform float screenBrightness;

vec3 ss_sun_direction() {
    return normalize(mat3(gbufferModelViewInverse) * sunPosition);
}

vec3 ss_moon_direction() {
    return -ss_sun_direction();
}
#endif
