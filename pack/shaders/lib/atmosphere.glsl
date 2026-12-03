#ifndef SUNSUN_ATMOSPHERE_GLSL
#define SUNSUN_ATMOSPHERE_GLSL
#include "/lib/uniforms.glsl"
#include "/lib/surface.glsl"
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

const float SS_PI = 3.14159265359;

uint ss_hash_u(ivec3 cell) {
    uvec3 p = uvec3(cell);
    uint h = p.x * 501125321u + p.y * 1136930381u + p.z * 1720413743u;
    h = (h ^ (h >> 15u)) * 1883322837u;
    h = (h ^ (h >> 13u)) * 3717610157u;
    return h ^ (h >> 16u);
}

float ss_hash3(ivec3 cell) {
    return float(ss_hash_u(cell)) * (1.0 / 4294967296.0);
}

float ss_noise3(vec3 position) {
    ivec3 cell = ivec3(floor(position));
    vec3 f = fract(position);
    vec3 w = f * f * (3.0 - 2.0 * f);
    float z0 = mix(mix(ss_hash3(cell), ss_hash3(cell + ivec3(1, 0, 0)), w.x),
        mix(ss_hash3(cell + ivec3(0, 1, 0)), ss_hash3(cell + ivec3(1, 1, 0)), w.x), w.y);
    float z1 = mix(mix(ss_hash3(cell + ivec3(0, 0, 1)), ss_hash3(cell + ivec3(1, 0, 1)), w.x),
        mix(ss_hash3(cell + ivec3(0, 1, 1)), ss_hash3(cell + ivec3(1, 1, 1)), w.x), w.y);
    return mix(z0, z1, w.z);
}

float ss_fractal3(vec3 p) {
    return ss_noise3(p) * 0.57 + ss_noise3(p * 2.03 + vec3(17.3, 9.1, 31.7)) * 0.28
        + ss_noise3(p * 4.19 + vec3(43.1, 12.8, 5.6)) * 0.15;
}

float ss_phase_rayleigh(float c) {
    return (3.0 / (16.0 * SS_PI)) * (1.0 + c * c);
}

// Henyey and Greenstein, "Diffuse Radiation in the Galaxy" (1941).
float ss_phase_aerosol(float c, float g) {
    float d = max(1.0 + g * g - 2.0 * g * c, 0.015);
    return (1.0 - g * g) / (4.0 * SS_PI * d * sqrt(d));
}

// Continuous, unoccluded atmospheric radiance. Shared by sky and fog, so the
// colour at the fog boundary is the colour of the sky behind it.
vec3 ss_atmosphere(vec3 direction) {
    vec3 ray = normalize(direction);
    vec3 sunDirection = ss_sun_direction();
    float rain = rainStrength;
    float elevation = max(ray.y, 0.0);
    float solarHeight = sunDirection.y;
    float solarCosine = clamp(dot(ray, sunDirection), -1.0, 1.0);
    float viewColumn = ss_air_column(elevation);
    float solarColumn = ss_air_column(solarHeight);
    float altitude = max(cameraPosition.y - 64.0, 0.0);
    vec3 rayleigh = vec3(0.045, 0.105, 0.255) * exp(-altitude / 8000.0);
    vec3 aerosol = vec3(0.014 + wetness * 0.026) * exp(-altitude / 1400.0);
    vec3 extinction = rayleigh + aerosol;
    vec3 transmission = exp(-extinction * viewColumn);
    vec3 solarTransmission = exp(-extinction * solarColumn * 0.52);
    vec3 scatter = (rayleigh * ss_phase_rayleigh(solarCosine)
        + aerosol * ss_phase_aerosol(solarCosine, 0.72)) / extinction;
    float sunlight = smoothstep(-0.16, 0.04, solarHeight);
    vec3 colour = 10.5 * solarTransmission * scatter * (1.0 - transmission) * sunlight;

    // A broad diffuse term softens the horizon after multiple scattering.
    float horizon = pow(1.0 - elevation, 4.0);
    float diffuseDay = smoothstep(-0.1, 0.2, solarHeight);
    colour += vec3(0.045, 0.085, 0.16) * horizon * diffuseDay;
    colour += vec3(0.016, 0.035, 0.062) * diffuseDay;

    // Clear high sun blends toward a diffuse blue fit; the aureole stays.
    float clearDay = smoothstep(0.10, 0.44, solarHeight) * (1.0 - rain);
    vec3 blueGradient = mix(vec3(0.120, 0.280, 0.550), vec3(0.021, 0.095, 0.300), pow(elevation, 0.48));
    vec3 aureole = ss_phase_aerosol(solarCosine, 0.78) * 0.025 * ss_sun_color()
        * smoothstep(0.0, 0.20, solarHeight);
    colour = mix(colour, blueGradient + aureole, clearDay * 0.90);

    // Long paths through the Earth's shadow keep a rose belt and violet air.
    float twilight = exp(-pow((solarHeight + 0.045) / 0.16, 2.0));
    float opposite = pow(max(-solarCosine, 0.0), 1.7);
    float roseBelt = exp(-pow((ray.y - 0.10) / 0.18, 2.0)) * opposite;
    colour += twilight * (vec3(0.11, 0.027, 0.037) * roseBelt
        + vec3(0.022, 0.016, 0.059) * (0.3 + 0.7 * elevation));

    float night = 1.0 - smoothstep(-0.16, -0.015, solarHeight);
    vec3 nightAir = mix(vec3(0.00030, 0.00065, 0.0018), vec3(0.00012, 0.00030, 0.0011), pow(elevation, 0.45));
    colour += nightAir * night;

    // Storm light is broad and subdued, not a white horizon curtain.
    vec3 stormGradient = mix(vec3(0.180, 0.230, 0.300), vec3(0.085, 0.120, 0.170), pow(elevation, 0.40));
    vec3 overcast = stormGradient * diffuseDay + nightAir * night * 0.55;
    colour = mix(colour, overcast, rain * 0.92);
    colour *= 1.0 - 0.43 * thunderStrength;
    return max(colour, vec3(0.0));
}

// ---- Sky detail (from 4aced69 sky.wgsl) ----

vec3 ss_star_layer(vec3 ray, float density, int seed) {
    vec3 a = abs(ray);
    vec2 projected = ray.xy / max(a.z, 0.0001);
    int face = ray.z > 0.0 ? 4 : 5;
    if (a.x >= a.y && a.x >= a.z) {
        projected = ray.zy / a.x;
        face = ray.x > 0.0 ? 0 : 1;
    } else if (a.y >= a.z) {
        projected = ray.xz / a.y;
        face = ray.y > 0.0 ? 2 : 3;
    }
    vec2 coordinate = projected * density;
    ivec3 cell = ivec3(ivec2(floor(coordinate)), face + seed);
    float lottery = ss_hash3(cell);
    vec3 bandAxis = normalize(vec3(0.32, 0.78, -0.54));
    float band = exp(-pow(dot(ray, bandAxis) / 0.16, 2.0));
    float presence = smoothstep(0.992 - band * 0.004, 0.999, lottery);
    vec2 jitter = vec2(ss_hash3(cell + ivec3(71, 13, 0)), ss_hash3(cell + ivec3(11, 89, 0)));
    vec2 offset = fract(coordinate) - (0.15 + jitter * 0.70);
    float radius = mix(0.050, 0.130, ss_hash3(cell + ivec3(19, 31, 0)));
    float pixel = max(length(fwidth(coordinate)) * 0.48, 0.025);
    float core = 1.0 - smoothstep(max(radius - pixel, 0.0), radius + pixel, length(offset));
    float energy = min(1.0, radius * radius / (pixel * pixel));
    vec3 colour = mix(vec3(0.72, 0.83, 1.0), vec3(1.0, 0.82, 0.64), ss_hash3(cell + ivec3(7, 47, 0)));
    float brightness = 0.45 + 3.8 * pow(ss_hash3(cell + ivec3(53, 29, 0)), 3.0);
    return colour * core * energy * presence * brightness;
}

vec3 ss_starfield(vec3 ray) {
    float visibility = (1.0 - smoothstep(-0.16, -0.035, ss_sun_direction().y))
        * (1.0 - rainStrength) * smoothstep(-0.02, 0.18, ray.y);
    if (visibility <= 0.0) return vec3(0.0);
    vec3 bandAxis = normalize(vec3(0.32, 0.78, -0.54));
    float band = exp(-pow(dot(ray, bandAxis) / 0.12, 2.0));
    float dust = ss_fractal3(ray * 43.0 + vec3(4.0, 11.0, 29.0));
    vec3 haze = vec3(0.007, 0.009, 0.015) * band * (0.15 + dust);
    vec3 stars = ss_star_layer(ray, 82.0, 61) * 0.75 + ss_star_layer(ray, 230.0, 0)
        + ss_star_layer(normalize(ray + vec3(0.013, 0.021, -0.008)), 415.0, 19);
    return (stars + haze) * visibility;
}

const float SS_SUN_RADIUS = 0.007;

vec3 ss_sun_disc(vec3 ray) {
    vec3 sunDirection = ss_sun_direction();
    float angular = length(cross(ray, sunDirection));
    float pixel = max(length(fwidth(ray)) * 0.5, 0.00015);
    float disc = 1.0 - smoothstep(SS_SUN_RADIUS - pixel, SS_SUN_RADIUS + pixel, angular);
    float facing = smoothstep(0.0, 0.1, dot(ray, sunDirection));
    float horizon = smoothstep(-0.015, 0.005, ray.y);
    return ss_sun_color() * disc * facing * horizon * 11.0
        * (1.0 - rainStrength * 0.86) * (1.0 - thunderStrength * 0.65);
}

// Procedural moon: a lit sphere cap whose terminator follows moonPhase
// (0 full .. 4 new), with soft mare shading. Replaces the vanilla sprite.
vec3 ss_moon_disc(vec3 ray) {
    vec3 moonDirection = ss_moon_direction();
    const float radius = 0.012;
    vec3 tangent = normalize(cross(moonDirection, vec3(0.0, 0.0, 1.0) + vec3(0.0001)));
    vec3 bitangent = cross(tangent, moonDirection);
    vec2 local = vec2(dot(ray, tangent), dot(ray, bitangent)) / radius;
    float r = length(local);
    float pixel = max(length(fwidth(local)) * 0.5, 0.02);
    float disc = (1.0 - smoothstep(1.0 - pixel, 1.0 + pixel, r)) * step(0.0, dot(ray, moonDirection));
    if (disc <= 0.0) return vec3(0.0);
    vec3 sphere = vec3(local, sqrt(max(1.0 - r * r, 0.0)));
    float phase = float(moonPhase) * (SS_PI / 4.0);
    vec3 light = vec3(sin(phase), 0.0, cos(phase));
    float lit = smoothstep(-0.06, 0.10, dot(sphere, light));
    float mare = 0.78 + 0.22 * ss_fractal3(vec3(local * 2.6, 5.0));
    float horizon = smoothstep(-0.015, 0.005, ray.y);
    return vec3(0.42, 0.45, 0.52) * disc * lit * mare * horizon * (1.0 - rainStrength * 0.9);
}

vec3 ss_rainbow(vec3 ray) {
    vec3 sunDirection = ss_sun_direction();
    float moisture = clamp((wetness - rainStrength) * 2.7, 0.0, 1.0) * (1.0 - rainStrength * 0.8);
    float lowSun = smoothstep(0.015, 0.12, sunDirection.y) * (1.0 - smoothstep(0.48, 0.70, sunDirection.y));
    float above = smoothstep(0.005, 0.045, ray.y);
    float angle = acos(clamp(dot(ray, -sunDirection), -1.0, 1.0));
    vec3 bands = exp(-pow((vec3(angle) - vec3(0.741, 0.727, 0.714)) / 0.010, vec3(2.0)));
    return bands * vec3(0.040, 0.033, 0.026) * moisture * lowSun * above;
}

// ---- Fog and aerial perspective (from 4aced69 fog.wgsl) ----
// Beer-Lambert attenuation with an analytic exponential height layer, applied
// once per pixel to whichever surface (vanilla or DH) owns it.

float ss_air_amount(vec3 position, float cameraHeight) {
    float distance = length(position);
    float day = ss_daylight();
    float dayTime = float(worldTime) / 24000.0;
    float morningPhase = fract(dayTime - 0.02 + 0.5) - 0.5;
    float morning = exp(-pow(morningPhase * 12.0, 2.0));
    float endHeight = cameraHeight + position.y;
    float lowLayer = exp(-max((cameraHeight + endHeight) * 0.5 - 63.0, 0.0) / 24.0);
    float outside = smoothstep(0.05, 0.75, ss_eye_light().y);
    float density = (0.00022 + 0.0038 * rainStrength
        + lowLayer * (0.00024 + morning * 0.0018 + (1.0 - day) * 0.0005))
        * mix(0.18, 1.0, outside);
    float physical = 1.0 - exp(-distance * density);
    // Terrain dissolves into the same sky colour at the end of loaded terrain.
    float limit = max(24.0, ss_terrain_limit());
    float edgeDistance = max(length(position.xz), abs(position.y));
    float edge = smoothstep(limit * 0.78, limit * 0.995, edgeDistance);
    return 1.0 - (1.0 - physical) * (1.0 - edge);
}

// Camera media and vision effects; they also cover sky rays.
vec3 ss_camera_fog(vec3 color, vec3 airResult, float distance) {
    vec3 result = airResult;
    vec2 eye = ss_eye_light();
    if (isEyeInWater == 1) {
        vec3 transmission = exp(-distance * vec3(0.17, 0.055, 0.025));
        float waterLight = ss_daylight() * eye.y + 0.018 * ss_moonlight() * eye.y * eye.y
            + 0.55 * pow(eye.x, 2.35);
        result = color * transmission + vec3(0.012, 0.10, 0.14) * (1.0 - transmission) * waterLight;
    } else if (isEyeInWater == 2) {
        result = mix(result, vec3(0.78, 0.12, 0.009), 1.0 - exp(-distance * 1.5));
    } else if (isEyeInWater == 3) {
        result = mix(result, vec3(0.60, 0.73, 0.82), smoothstep(0.2, 3.0, distance));
    }
    float obscured = max(blindness, darknessFactor);
    result *= 1.0 - smoothstep(2.0, 18.0, distance) * obscured * 0.96;
    return result;
}

// position: eye-relative world offset in blocks; skyLight: the surface's
// sky level. An enclosed ray cannot collect an unoccluded blue sky.
vec3 ss_fog(vec3 color, vec3 position, float cameraHeight, float skyLight) {
    float distance = length(position);
    vec3 air = ss_atmosphere(position / max(distance, 0.001));
    float open = min(clamp(skyLight, 0.0, 1.0), ss_eye_light().y);
    float amount = ss_air_amount(position, cameraHeight);
    // Haze scatters sunlight forward: a warm glow around the sun that grows
    // with distance and low sun, and thickens near the ground at the horizon.
    vec3 ray = position / max(distance, 0.001);
    float sunDot = max(dot(ray, ss_sun_direction()), 0.0);
    float lowSun = 1.0 - smoothstep(0.05, 0.45, ss_sun_direction().y);
    air += ss_sun_color() * ss_daylight() * (pow(sunDot, 5.0) * (0.10 + 0.22 * lowSun) * (1.0 - rainStrength));
    air *= smoothstep(0.03, 0.60, open);
    float hazy = 1.0 - exp(-distance * 0.00045 * (1.0 + lowSun) * mix(0.25, 1.0, smoothstep(0.05, 0.75, ss_eye_light().y)));
    amount = 1.0 - (1.0 - amount) * (1.0 - hazy * 0.55);
    return ss_camera_fog(color, mix(color, air, amount), distance);
}
#endif
