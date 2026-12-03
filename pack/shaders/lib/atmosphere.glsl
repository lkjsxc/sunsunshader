#ifndef SUNSUN_ATMOSPHERE_GLSL
#define SUNSUN_ATMOSPHERE_GLSL
#include "/lib/uniforms.glsl"
// Original atmospheric approximation for Sunsun Shader (from 4aced69
// atmosphere.wgsl). Physical basis: Bruneton and Neyret, "Precomputed
// Atmospheric Scattering" (2008), section 2; analytic fit, no lookup tables.

// A finite horizon column accounts for the atmosphere's curvature.
float ss_air_column(float elevation) {
    float above = max(elevation, 0.0);
    return inversesqrt(above * above + 0.0016);
}

float ss_daylight() {
    return smoothstep(-0.065, 0.09, ss_sun_direction().y);
}

float ss_moonlight() {
    return smoothstep(-0.035, 0.16, ss_moon_direction().y)
        * (1.0 - smoothstep(-0.13, 0.015, ss_sun_direction().y))
        * (1.0 - 0.7 * rainStrength);
}

// Unit red-channel irradiance; visibility is supplied by ss_daylight.
vec3 ss_sun_color() {
    float column = ss_air_column(ss_sun_direction().y);
    vec3 transmission = exp(-vec3(0.045, 0.105, 0.255) * column * 0.56);
    vec3 direct = transmission / max(transmission.r, 0.0001);
    return mix(direct * vec3(1.0, 0.965, 0.915), vec3(0.66, 0.71, 0.76), rainStrength * 0.72);
}
#endif
