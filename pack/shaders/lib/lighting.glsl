#ifndef SUNSUN_LIGHTING_GLSL
#define SUNSUN_LIGHTING_GLSL
#include "/lib/uniforms.glsl"
// Shared surface lighting in linear light. Inputs follow lib/surface.glsl.
// Neutral stage: grey sky and block light from the normalized light levels;
// zero incoming light stays zero.
vec3 ss_surface_light(vec3 normal, vec2 light, float emission) {
    float day = smoothstep(-0.065, 0.09, ss_sun_direction().y);
    float sky = light.y * light.y * mix(0.08, 1.0, day);
    float block = light.x * light.x;
    return vec3(max(sky, block)) + vec3(emission);
}
#endif
