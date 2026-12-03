#ifndef SUNSUN_SKY_GLSL
#define SUNSUN_SKY_GLSL
#include "/lib/atmosphere.glsl"
#include "/lib/clouds.glsl"
// The full sky: clear atmosphere, stars, sun, moon and rainbow, then clouds over
// them. The deferred sky and water reflections both call this, so they agree.

vec3 ss_sky_clouds(vec3 direction, bool reflected, float angularCone) {
    vec3 ray = normalize(direction);
    vec3 air = ss_atmosphere(ray);
    vec3 colour = air + ss_starfield(ray) + ss_sun_disc(ray) + ss_moon_disc(ray) + ss_rainbow(ray);
    float transmission;
    return ss_world_bound(ss_clouds(ray, colour, air, reflected, angularCone, transmission));
}

vec3 ss_sky(vec3 direction) {
    return ss_sky_clouds(direction, false, 2.0 / max(viewHeight * abs(gbufferProjection[1][1]), 1.0));
}
#endif
