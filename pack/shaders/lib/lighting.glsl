#ifndef SUNSUN_LIGHTING_GLSL
#define SUNSUN_LIGHTING_GLSL
#include "/lib/uniforms.glsl"
#include "/lib/surface.glsl"
#include "/lib/atmosphere.glsl"
#include "/lib/shadow.glsl"
// Sunsun surface lighting in linear light (from 4aced69 lighting.wgsl).
// Directional visibility controls direct light; the voxel skylight controls
// diffuse sky and ground bounce, independently. Zero incoming light stays zero.

const vec3 SS_LAMP = vec3(1.0, 0.48, 0.21);

// Daylight shade target as retained diffuse light: sky levels
// <= 9 / 12 / 14 / 15 retain 0.35 / 0.60 / 0.85 / 1.0 with C1 joins.
float ss_daylight_sky_share(float sky) {
    if (sky <= 9.0 / 15.0) return 0.35;
    if (sky >= 1.0) return 1.0;
    if (sky < 12.0 / 15.0) return mix(0.35, 0.60, smoothstep(9.0 / 15.0, 12.0 / 15.0, sky));
    if (sky < 14.0 / 15.0) return mix(0.60, 0.85, smoothstep(12.0 / 15.0, 14.0 / 15.0, sky));
    return mix(0.85, 1.0, smoothstep(14.0 / 15.0, 1.0, sky));
}

// Daylight lamp share: cast block light fades to 10 % under open sky.
float ss_daylight_lamp_share(float sky) {
    if (sky <= 3.0 / 15.0) return 1.0;
    if (sky >= 1.0) return 0.10;
    if (sky < 6.0 / 15.0) return mix(1.0, 0.90, smoothstep(3.0 / 15.0, 6.0 / 15.0, sky));
    if (sky < 9.0 / 15.0) return mix(0.90, 0.65, smoothstep(6.0 / 15.0, 9.0 / 15.0, sky));
    if (sky < 12.0 / 15.0) return mix(0.65, 0.40, smoothstep(9.0 / 15.0, 12.0 / 15.0, sky));
    if (sky < 14.0 / 15.0) return mix(0.40, 0.20, smoothstep(12.0 / 15.0, 14.0 / 15.0, sky));
    return mix(0.20, 0.10, smoothstep(14.0 / 15.0, 1.0, sky));
}

// Irradiance multiplier for albedo. light = (block, sky) levels in 0..1.
// shadow is the colour visibility of the shadow light from the shadow map; the
// sky level still gates direct light, so sealed spaces stay exactly dark where
// the map cannot see the roof (DH terrain, unloaded chunks).
vec3 ss_surface_light(vec3 normal, vec2 light, float emission, vec3 shadow) {
    vec3 sunDirection = ss_sun_direction();
    float day = ss_daylight();
    float night = ss_moonlight();
    float skyLevel = clamp(light.y, 0.0, 1.0);
    float open = pow(skyLevel, 0.95);
    if (day > 0.0) open *= ss_daylight_sky_share(skyLevel);
    float up = max(normal.y, 0.0);
    float skyDirection = 0.66 + 0.34 * up;
    float rain = rainStrength;
    float directWeather = 1.0 - rain * 0.88;
    float ndl = max(dot(normal, sunDirection), 0.0);
    float ndm = max(dot(normal, -sunDirection), 0.0);
    float directOpen = smoothstep(0.015, 0.38, skyLevel);
    vec3 skyFill = mix(vec3(0.235, 0.31, 0.45), vec3(0.31, 0.34, 0.39), rain) * (0.78 * day);
    vec3 bounce = vec3(0.070, 0.058, 0.040) * day * (1.0 - rain * 0.45) * (0.75 - 0.40 * up);
    vec3 sunlight = ss_sun_color() * (1.45 * ndl * day * directWeather);
    vec3 moonlight = vec3(0.040, 0.066, 0.125) * ndm * night;
    // Moonlit night sky ambient keeps open terrain readable and blue; it
    // scales with the sky level, so sealed spaces stay exactly black.
    vec3 nightFill = vec3(0.020, 0.034, 0.070) * night;
    vec3 illumination = open * (skyFill * skyDirection + bounce + nightFill * skyDirection)
        + directOpen * shadow * (sunlight + moonlight);
    float blockLevel = clamp(light.x, 0.0, 1.0);
    float lampShare = 1.0;
    if (day > 0.0 && emission <= 0.0 && skyLevel > 3.0 / 15.0) {
        float fade = day * (1.0 - 0.5 * clamp(rain, 0.0, 1.0));
        lampShare = 1.0 - fade * (1.0 - ss_daylight_lamp_share(skyLevel));
    }
    illumination += SS_LAMP * (pow(blockLevel, 6.5) * 3.4) * lampShare;
    return mix(illumination, max(illumination, vec3(0.9)), nightVision);
}

vec3 ss_surface_emission(vec3 albedo, float amount) {
    return albedo * amount * (1.0 + 1.1 * amount);
}

// Full surface response: lit albedo plus emission with the source shoulder,
// bounded to the world range.
vec3 ss_shade(vec3 albedo, vec3 normal, vec2 light, float emission, vec3 shadow, float grassTransmission) {
    vec3 illumination = ss_surface_light(normal, light, emission, shadow);
    if (grassTransmission > 0.0) {
        // Low-angle light crosses the thin tips of the blades. Keep the same
        // skylight and shadow gates as direct light on the meadow.
        float grazingSun = 1.0 - smoothstep(0.08, 0.46, ss_sun_direction().y);
        float sun = 0.33 * grazingSun * ss_daylight() * (1.0 - rainStrength * 0.88);
        illumination += ss_sun_color() * shadow * (grassTransmission * sun * smoothstep(0.015, 0.38, light.y));
    }
    vec3 color = albedo * illumination;
    color += ss_surface_emission(albedo, emission);
    if (emission > 0.001) {
        // Continuous source shoulder avoids a flat hue-normalized lava plateau.
        float peak = max(color.r, max(color.g, color.b));
        float sourcePeak = 1.0 - exp(-max(peak, 0.0) * 1.10);
        color *= mix(1.0, sourcePeak / max(peak, 0.00001), clamp(emission, 0.0, 1.0));
    }
    return ss_world_bound(color);
}
#endif
