#ifndef SUNSUN_UNIFORMS_GLSL
#define SUNSUN_UNIFORMS_GLSL
// Loader uniforms shared by the libraries; declared once per program.
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjectionInverse;
uniform vec3 sunPosition;
uniform vec3 cameraPosition;

vec3 ss_sun_direction() {
    return normalize(mat3(gbufferModelViewInverse) * sunPosition);
}
#endif
