#ifndef SUNSUN_SUN_VISIBILITY_GLSL
#define SUNSUN_SUN_VISIBILITY_GLSL
#include "/lib/lod/depth.glsl"
#include "/lib/clouds.glsl"

vec2 ss_sun_screen_position(vec3 viewRay) {
    vec4 ndc = gbufferProjection * vec4(viewRay, 0.0);
    return ndc.xy / ndc.w * 0.5 + 0.5;
}

// Interpolate visibility between texel centers. Interpolating depth first
// would treat nearly every footprint touching a leaf edge as fully blocked.
float ss_sky_coverage(sampler2D depth, vec2 uv) {
    ivec2 last = textureSize(depth, 0) - 1;
    vec2 texel = uv * vec2(last + 1) - 0.5;
    ivec2 low = ivec2(floor(texel));
    vec2 f = fract(texel);
    float a = texelFetch(depth, clamp(low, ivec2(0), last), 0).r;
    float b = texelFetch(depth, clamp(low + ivec2(1, 0), ivec2(0), last), 0).r;
    float c = texelFetch(depth, clamp(low + ivec2(0, 1), ivec2(0), last), 0).r;
    float d = texelFetch(depth, clamp(low + ivec2(1), ivec2(0), last), 0).r;
    vec4 sky = step(vec4(1.0), vec4(a, b, c, d));
    return mix(mix(sky.x, sky.y, f.x), mix(sky.z, sky.w, f.x), f.y);
}

float ss_solar_ray_visibility(vec3 viewRay, float angularCone) {
    vec2 uv = ss_sun_screen_position(viewRay);
    if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) return 0.0;
    float sky = ss_sky_coverage(depthtex0, uv);
#ifdef DISTANT_HORIZONS
    if (sky > 0.0) sky *= ss_sky_coverage(dhDepthTex0, uv);
#endif
    if (sky <= 0.0) return 0.0;

    vec3 ray = ss_view_direction(viewRay);
    float transmission;
    ss_clouds(ray, vec3(0.0), vec3(0.0), false, angularCone, transmission);
    return sky * transmission;
}

vec3 ss_sun_flare_sample() {
    vec3 sun = normalize(sunPosition);
    float altitude = ss_sun_direction().y;
    if (sun.z >= -0.01 || altitude <= 0.015 || isEyeInWater != 0) return vec3(0.0);
    vec2 uv = ss_sun_screen_position(sun);
    vec2 edge = min(uv, 1.0 - uv);
    float fade = smoothstep(0.005, 0.13, min(edge.x, edge.y))
        * smoothstep(0.015, 0.37, altitude)
        * (1.0 - rainStrength * 0.86) * (1.0 - thunderStrength * 0.65)
        * (1.0 - blindness) * (1.0 - darknessFactor);
    if (fade <= 0.0) return vec3(0.0);

    vec3 right = normalize(cross(sun, vec3(0.0, 1.0, 0.0)));
    vec3 up = cross(right, sun);
    float angularCone = 2.0 / max(viewHeight * abs(gbufferProjection[1][1]), 1.0);
    float visible = 2.0 * ss_solar_ray_visibility(sun, angularCone);
    // One center and eight equally spaced points in the visible sun disc.
    for (int i = 0; i < 8; i++) {
        float angle = float(i) * (SS_PI / 4.0);
        vec3 offset = cos(angle) * right + sin(angle) * up;
        visible += ss_solar_ray_visibility(normalize(sun + (SS_SUN_RADIUS * 0.77) * offset), angularCone);
    }
    return vec3(uv, visible * 0.1 * fade);
}

#endif
