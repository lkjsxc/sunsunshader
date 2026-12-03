#ifndef SUNSUN_CLOUDS_GLSL
#define SUNSUN_CLOUDS_GLSL
#include "/lib/atmosphere.glsl"
// Layered volumetric cumulus and a high cirrus sheet (from 4aced69
// clouds.wgsl). Analytic ellipsoid supports keep silhouettes continuous;
// world-space erosion breaks their edges. Transport is Beer-Lambert extinction
// along the ray with one light-direction chord for self-shadow. Clouds are
// part of the sky function, so the deferred sky and the water reflection draw
// identical clouds on both routes; neither vanilla nor DH cloud geometry is used.
// Not ported: cloud shadows on the ground and the rain stratus deck (heavy rain
// instead thickens and darkens the cumulus).

const float SS_CUMULUS_CELL = 400.0;
const float SS_CUMULUS_BOTTOM = 184.0;
const float SS_CUMULUS_TOP = 440.0;

struct SsCumulusLobe {
    vec3 centre;
    vec3 radius;
    float base;
    float feather;
};

// A closed wind path: the hourly wrap of frameTimeCounter meets itself.
vec2 ss_periodic_drift(vec2 velocity) {
    float secondsPerRadian = 3600.0 / (2.0 * SS_PI);
    float angle = frameTimeCounter / secondsPerRadian;
    vec2 perpendicular = vec2(-velocity.y, velocity.x);
    return secondsPerRadian * (velocity * sin(angle) + perpendicular * (1.0 - cos(angle)));
}

vec4 ss_cumulus_seed(ivec2 cell) {
    return vec4(ss_hash3(ivec3(cell, 73)), ss_hash3(ivec3(cell, 151)),
        ss_hash3(ivec3(cell, 239)), ss_hash3(ivec3(cell, 311)));
}

float ss_cumulus_base(vec4 seed) {
    return 188.0 + seed.z * 54.0;
}

int ss_cumulus_count(vec4 seed) {
    return 3 + int(seed.x > 0.18) + int(seed.x > 0.57);
}

SsCumulusLobe ss_cumulus_lobe(ivec2 cell, vec4 seed, int index) {
    vec3 random = vec3(ss_hash3(ivec3(cell, 397 + index * 71)),
        ss_hash3(ivec3(cell, 433 + index * 113)),
        ss_hash3(ivec3(cell, 487 + index * 181)));
    vec3 centre = vec3((vec2(cell) + 0.5) * SS_CUMULUS_CELL, 0.0).xzy;
    vec2 jitter = (seed.xy - 0.5) * 66.0;
    float scale = 0.44 + seed.w * 0.72;
    float development = ss_hash3(ivec3(cell, 617));
    float verticalScale = mix(0.42, 1.48, smoothstep(0.10, 0.92, development));
    vec2 axis = normalize(seed.xy - 0.5 + vec2(0.001, 0.0));
    vec2 offset = vec2(0.0);
    vec3 radius = vec3(100.0, 46.0, 81.0);
    float lift = 0.48;
    if (index == 1) { offset = vec2(-60.0, -12.0); radius = vec3(66.0, 55.0, 60.0); lift = 0.61; }
    if (index == 2) { offset = vec2(47.0, 23.0); radius = vec3(75.0, 67.0, 59.0); lift = 0.78; }
    if (index == 3) { offset = vec2(12.0, -48.0); radius = vec3(56.0, 42.0, 66.0); lift = 0.44; }
    if (index == 4) { offset = vec2(-12.0, 18.0); radius = vec3(58.0, 84.0, 54.0); lift = 1.08; }
    offset += (random.xz - 0.5) * 28.0;
    vec2 turned = vec2(offset.x * axis.x - offset.y * axis.y,
        offset.x * axis.y + offset.y * axis.x) * scale + jitter;
    radius *= scale * (0.78 + random * 0.42);
    float widthScale = mix(0.76, 1.0, smoothstep(0.08, 0.65, development));
    radius *= vec3(widthScale, 1.0, widthScale);
    radius.y *= (0.72 + seed.y * 0.58) * verticalScale;
    // Every support stays inside its traversal cell, jitter included.
    radius.x = min(radius.x, 197.0 - abs(turned.x));
    radius.z = min(radius.z, 197.0 - abs(turned.y));
    float base = ss_cumulus_base(seed) + (random.y - 0.5) * 16.0;
    radius.y = min(radius.y, (SS_CUMULUS_TOP - 4.0 - base) / (1.0 + lift));
    return SsCumulusLobe(centre + vec3(turned.x, base + lift * radius.y, turned.y),
        radius, base, 11.0 + random.x * 9.0);
}

// Reflection rays carry a cone: widen the lobe to the cone's footprint while
// keeping its density integral, so distant reflected clouds do not crawl.
SsCumulusLobe ss_cumulus_cone_lobe(SsCumulusLobe lobe, ivec2 cell, vec3 origin, vec3 ray, float angularDiameter) {
    float distance = max(dot(lobe.centre - origin, ray), 0.0);
    float diameter = distance * angularDiameter;
    vec3 added = (7.0 / 16.0) * diameter * diameter * max(vec3(1.0) - ray * ray, vec3(0.0));
    vec2 cellCentre = (vec2(cell) + 0.5) * SS_CUMULUS_CELL;
    vec2 horizontalLimit = vec2(197.0) - abs(lobe.centre.xz - cellCentre);
    vec3 limit = vec3(horizontalLimit.x, SS_CUMULUS_TOP - 4.0 - lobe.centre.y, horizontalLimit.y);
    vec3 radius = min(sqrt(lobe.radius * lobe.radius + added), max(limit, lobe.radius));
    float baseMidpoint = lobe.base + lobe.feather * 0.5;
    float baseLimit = max(lobe.feather, 2.0 * (baseMidpoint - SS_CUMULUS_BOTTOM - 3.0));
    float feather = min(sqrt(lobe.feather * lobe.feather + added.y * (36.0 / 7.0)), baseLimit);
    return SsCumulusLobe(lobe.centre, radius, baseMidpoint - feather * 0.5, feather);
}

float ss_cumulus_cone_mass(SsCumulusLobe original, SsCumulusLobe filtered) {
    return (original.radius.x * original.radius.y * original.radius.z)
        / max(filtered.radius.x * filtered.radius.y * filtered.radius.z, 0.001);
}

float ss_cumulus_integral(float depth, float a, float n, float f) {
    return depth * (f - n) - a * (f * f * f - n * n * n) / 3.0;
}

float ss_cumulus_feather_integral(float depth, float a, float n, float f, float intercept, float slope) {
    float firstMoment = depth * (f * f - n * n) * 0.5 - a * (f * f * f * f - n * n * n * n) * 0.25;
    return intercept * ss_cumulus_integral(depth, a, n, f) + slope * firstMoment;
}

// Coarse support and exact mass: (near, far, mass). Empty supports cost no
// density evaluations.
vec3 ss_cumulus_chord(SsCumulusLobe lobe, vec3 origin, vec3 ray, float start, float finish) {
    vec3 p = (origin - lobe.centre) / lobe.radius;
    vec3 d = ray / lobe.radius;
    float a = dot(d, d);
    float middle = -dot(p, d) / a;
    float depth = 1.0 - dot(p, p) + middle * middle * a;
    if (depth <= 0.0) return vec3(0.0);
    float halfChord = sqrt(depth / a);
    float nearT = max(middle - halfChord, start);
    float farT = min(middle + halfChord, finish);
    if (farT <= nearT) return vec3(0.0);
    float yNear = origin.y + ray.y * nearT;
    float yFar = origin.y + ray.y * farT;
    if (max(yNear, yFar) <= lobe.base) return vec3(0.0);
    float feather = lobe.feather;
    if (min(yNear, yFar) >= lobe.base + feather) {
        float mass = ss_cumulus_integral(depth, a, nearT - middle, farT - middle);
        return vec3(nearT, farT, max(mass, 0.0));
    }
    if (abs(ray.y) < 0.000001) {
        float weight = clamp((origin.y - lobe.base) / feather, 0.0, 1.0);
        float mass = ss_cumulus_integral(depth, a, nearT - middle, farT - middle) * weight;
        return vec3(nearT, farT, max(mass, 0.0));
    }
    float baseHit = (lobe.base - origin.y) / ray.y;
    float fullHit = (lobe.base + feather - origin.y) / ray.y;
    if (ray.y > 0.0) nearT = max(nearT, baseHit);
    else farT = min(farT, baseHit);
    if (farT <= nearT) return vec3(0.0);
    float rampNear = max(nearT, min(baseHit, fullHit));
    float rampFar = min(farT, max(baseHit, fullHit));
    float mass = 0.0;
    if (rampFar > rampNear) {
        float intercept = (origin.y + ray.y * middle - lobe.base) / feather;
        mass = ss_cumulus_feather_integral(depth, a, rampNear - middle, rampFar - middle, intercept, ray.y / feather);
    }
    float fullNear = ray.y > 0.0 ? max(nearT, fullHit) : nearT;
    float fullFar = ray.y > 0.0 ? farT : min(farT, fullHit);
    if (fullFar > fullNear) mass += ss_cumulus_integral(depth, a, fullNear - middle, fullFar - middle);
    return vec3(nearT, farT, max(mass, 0.0));
}

// Erosion is evaluated in the advected world; frequencies smaller than the
// pixel footprint fade out, so edges do not crawl when the view pans.
float ss_cumulus_density(SsCumulusLobe lobe, vec3 point, float footprint) {
    vec3 local = (point - lobe.centre) / lobe.radius;
    float support = 1.0 - dot(local, local);
    if (support <= 0.0) return 0.0;
    float broadWeight = 1.0 - smoothstep(8.0, 30.0, footprint);
    float broad = 0.5;
    if (broadWeight > 0.001) broad = mix(0.5, ss_noise3(point * 0.045 + vec3(17.1, 3.7, 41.3)), broadWeight);
    float fineWeight = 1.0 - smoothstep(4.0, 13.0, footprint);
    float fine = 0.5;
    if (fineWeight > 0.001) fine = mix(0.5, ss_noise3(point * 0.112 + vec3(31.7, 11.3, 7.9)), fineWeight);
    float erosion = 0.49 - broad * 0.64 + (0.5 - fine) * 0.30;
    if (footprint < 5.0) {
        float fringe = ss_noise3(point * 0.235 + vec3(9.1, 53.7, 2.3));
        erosion += (0.5 - fringe) * 0.10 * (1.0 - smoothstep(1.5, 5.0, footprint));
    }
    float feather = smoothstep(0.0, lobe.feather, point.y - lobe.base);
    return max(support - clamp(erosion, 0.015, 0.49), 0.0) * feather;
}

vec3 ss_cumulus_eroded_chord(SsCumulusLobe lobe, vec3 origin, vec3 ray, float start, float finish,
        int sampleCap, float angularCone) {
    vec3 chord = ss_cumulus_chord(lobe, origin, ray, start, finish);
    if (chord.z <= 0.0001) return chord;
    int samples = min(4, sampleCap);
    float length = chord.y - chord.x;
    float footprint = max(chord.x, 0.0) * angularCone;
    float mass = 0.0;
    for (int i = 0; i < 4; i++) {
        if (i >= samples) break;
        float distance = mix(chord.x, chord.y, (float(i) + 0.5) / float(samples));
        mass += ss_cumulus_density(lobe, origin + ray * distance, footprint);
    }
    mass = min(mass * length / float(samples), chord.z);
    return vec3(chord.xy, mass);
}

vec3 ss_cumulus_origin(vec3 world) {
    vec2 wind = ss_periodic_drift(vec2(0.29, 0.11));
    return world - vec3(wind.x, 0.0, wind.y);
}

// Cumulus transport along one ray. `air` is the clear sky colour in that
// direction (distant clouds dissolve into it). `reflected` selects the short
// cone-filtered traversal used by water.
vec3 ss_cumulus_transport(vec3 ray, vec3 behind, vec3 air, vec3 originWorld,
                          bool reflected, float angularCone, out float transmission) {
    transmission = 1.0;
    vec3 origin = ss_cumulus_origin(originWorld);
    int count = 10;
    float range = 2400.0;
    int sampleCap = 2;
    if (reflected) { count = 7; range = 1500.0; }
    float start = 0.0;
    float finish = range;
    if (abs(ray.y) < 0.0001) {
        if (origin.y < SS_CUMULUS_BOTTOM || origin.y > SS_CUMULUS_TOP) return behind;
    } else {
        float t0 = (SS_CUMULUS_BOTTOM - origin.y) / ray.y;
        float t1 = (SS_CUMULUS_TOP - origin.y) / ray.y;
        start = max(min(t0, t1), 0.0);
        finish = min(finish, max(t0, t1));
    }
    if (finish <= start) return behind;
    vec3 sunDir = ss_sun_direction();
    vec3 moonDir = ss_moon_direction();
    float rain = rainStrength;
    float sunlit = smoothstep(-0.18, 0.06, sunDir.y);
    vec3 sunColour = ss_sun_color() * sunlit * (1.0 - thunderStrength * 0.45) * (1.0 - rain * 0.55);
    vec3 ambient = mix(vec3(0.002, 0.0045, 0.011), vec3(0.135, 0.200, 0.30),
        smoothstep(-0.16, 0.20, sunDir.y)) * (1.0 - rain * 0.35);
    vec3 moonColour = vec3(0.022, 0.038, 0.075) * ss_moonlight();
    vec3 light = sunlit > 0.05 ? sunDir : moonDir;
    float forward = pow(max(dot(ray, sunDir), 0.0), 12.0);
    float dusk = (1.0 - smoothstep(0.02, 0.30, sunDir.y)) * sunlit;
    ivec2 cell = ivec2(floor((origin + ray * (start + 0.001)).xz / SS_CUMULUS_CELL));
    ivec2 direction = ivec2(ray.x >= 0.0 ? 1 : -1, ray.z >= 0.0 ? 1 : -1);
    vec2 crossingStep = SS_CUMULUS_CELL / max(abs(ray.xz), vec2(0.000001));
    vec2 boundary = (vec2(cell) + vec2(direction.x > 0 ? 1.0 : 0.0, direction.y > 0 ? 1.0 : 0.0)) * SS_CUMULUS_CELL;
    vec2 slope = vec2(abs(ray.x) > 0.000001 ? ray.x : 0.000001, abs(ray.z) > 0.000001 ? ray.z : 0.000001);
    vec2 crossing = (boundary - origin.xz) / slope;
    vec3 radiance = vec3(0.0);
    for (int c = 0; c < 10; c++) {
        if (c >= count || start >= finish || transmission < 0.012) break;
        vec4 seed = ss_cumulus_seed(cell);
        if (seed.z >= 0.30) {
            float mass = 0.0;
            float weightedFront = 0.0;
            float weightedResolved = 0.0;
            float weightedBulkDepth = 0.0;
            int lobes = ss_cumulus_count(seed);
            for (int i = 0; i < 5; i++) {
                if (i >= lobes) break;
                SsCumulusLobe original = ss_cumulus_lobe(cell, seed, i);
                SsCumulusLobe lobe = original;
                if (reflected) lobe = ss_cumulus_cone_lobe(original, cell, origin, ray, angularCone);
                vec3 chord = ss_cumulus_eroded_chord(lobe, origin, ray, start, finish, sampleCap, angularCone);
                float normalization = ss_cumulus_cone_mass(original, lobe);
                float filteredMass = chord.z * normalization;
                mass += filteredMass;
                weightedFront += mix(chord.x, chord.y, 0.31) * filteredMass;
                if (reflected && filteredMass > 0.0001) {
                    weightedResolved += filteredMass * smoothstep(0.30, 0.90, normalization);
                    vec3 lightAxis = light / original.radius;
                    float meanColumn = (8.0 / 15.0) / sqrt(dot(lightAxis, lightAxis));
                    weightedBulkDepth += filteredMass * meanColumn * (0.036 * 0.72);
                }
            }
            if (mass > 0.001) {
                float distance = weightedFront / mass;
                vec3 point = origin + ray * distance;
                float resolved = reflected ? clamp(weightedResolved / mass, 0.0, 1.0) : 1.0;
                float lightMass = 0.0;
                if (resolved > 0.001) {
                    for (int i = 0; i < 5; i++) {
                        if (i >= lobes) break;
                        SsCumulusLobe original = ss_cumulus_lobe(cell, seed, i);
                        SsCumulusLobe lobe = original;
                        if (reflected) lobe = ss_cumulus_cone_lobe(original, cell, origin, ray, angularCone);
                        lightMass += ss_cumulus_chord(lobe, point, light, 0.0, 1000.0).z
                            * 0.72 * ss_cumulus_cone_mass(original, lobe);
                    }
                }
                float lit = exp(-lightMass * 0.036);
                if (reflected) {
                    float opticalDepth = max(weightedBulkDepth / mass, 0.0001);
                    float bulkLight = (1.0 - exp(-opticalDepth)) / opticalDepth;
                    lit = mix(bulkLight, lit, resolved);
                }
                float height = clamp((point.y - ss_cumulus_base(seed)) / 135.0, 0.0, 1.0);
                float thinRim = exp(-mass * 0.027) * (1.0 - exp(-mass * 0.20));
                vec3 source = ambient * (0.65 + 0.65 * height)
                    + (sunColour * (0.055 + lit * 1.25) + moonColour * (0.18 + lit * 0.82))
                    // A rim belongs to the lit flank, not the whole lower silhouette.
                    + sunColour * forward * thinRim * resolved
                        * (0.15 + 0.85 * sqrt(lit)) * (0.70 + dusk * 0.25)
                    + sunColour * dusk * (1.0 - height) * 0.045;
                float airMix = 1.0 - exp(-max(distance - 700.0, 0.0) / 5200.0);
                float fade = 1.0 - smoothstep(range * 0.72, range, distance);
                float opacity = (1.0 - exp(-mass * 0.052 * (1.0 + rain * 0.6))) * fade;
                radiance += mix(source, air, airMix) * opacity * transmission;
                transmission *= 1.0 - opacity;
            }
        }
        if (crossing.x < crossing.y) {
            start = crossing.x;
            crossing.x += crossingStep.x;
            cell.x += direction.x;
        } else {
            start = crossing.y;
            crossing.y += crossingStep.y;
            cell.y += direction.y;
        }
    }
    return behind * transmission + radiance;
}

// A separate high layer of sheared, broken filaments.
vec3 ss_cirrus(vec3 ray, vec3 behind, vec3 originWorld, float angularCone, out float transmission) {
    transmission = 1.0;
    if (abs(ray.y) <= 0.018) return behind;
    float distance = (510.0 - originWorld.y) / ray.y;
    if (distance <= 0.0 || distance >= 11000.0) return behind;
    float footprint = distance * angularCone / max(abs(ray.y), 0.018);
    float warpWeight = 1.0 - smoothstep(0.18, 0.65, footprint * 0.00292);
    float broadWeight = 1.0 - smoothstep(0.18, 0.65, footprint * 0.0038);
    float primaryWeight = 1.0 - smoothstep(0.18, 0.65, footprint * 0.0095);
    float fineWeight = 1.0 - smoothstep(0.18, 0.55, footprint * 0.014);
    vec3 point = originWorld + ray * distance;
    vec2 wind = ss_periodic_drift(vec2(0.00012, -0.00024));
    vec3 coordinate = vec3(point.x * 0.00065 + point.z * 0.0011 + wind.x,
        point.z * 0.0038 - point.x * 0.0008 + wind.y, 4.3);
    float warp = 0.5;
    if (warpWeight > 0.001 && primaryWeight > 0.001)
        warp = mix(0.5, ss_noise3(coordinate * 0.75 + vec3(7.4, 18.2, 9.1)), warpWeight);
    float broad = 0.5;
    if (broadWeight > 0.001)
        broad = mix(0.5, ss_noise3(vec3(point.x * 0.0024 + wind.x, 17.9, point.z * 0.0024 + wind.y)), broadWeight);
    float primary = 0.5;
    if (primaryWeight > 0.001)
        primary = mix(0.5, ss_noise3(coordinate + vec3(warp * 1.4, warp * 0.8, 0.0)), primaryWeight);
    float fine = 0.5;
    if (fineWeight > 0.001)
        fine = mix(0.5, ss_noise3(coordinate * vec3(1.8, 3.1, 1.0) + vec3(11.0)), fineWeight);
    float fibres = primary * 0.66 + fine * 0.34;
    float amount = smoothstep(0.46, 0.72, broad) * smoothstep(0.46, 0.75, fibres) * 0.20
        * (1.0 - smoothstep(4500.0, 11000.0, distance)) * (1.0 - rainStrength * 0.85);
    transmission = 1.0 - amount;
    vec3 sunDir = ss_sun_direction();
    float twilight = smoothstep(-0.23, 0.05, sunDir.y);
    float forward = pow(max(dot(ray, sunDir), 0.0), 8.0);
    vec3 colour = ss_sun_color() * twilight * (0.60 + forward * 0.25)
        + vec3(0.015, 0.028, 0.054) * ss_moonlight();
    return mix(behind, colour, amount);
}

// Overworld only: Nether/End skies carry no weather clouds. `air` is the clear
// sky colour for this ray (the distant-cloud tint), `behind` everything the
// clouds cover (sky, stars, sun, moon).
vec3 ss_clouds(vec3 ray, vec3 behind, vec3 air, bool reflected, float angularCone,
               out float transmission) {
    float cirrusTransmission;
    vec3 high = ss_cirrus(ray, behind, cameraPosition, angularCone, cirrusTransmission);
    vec3 colour = ss_cumulus_transport(ray, high, air, cameraPosition, reflected, angularCone, transmission);
    transmission *= cirrusTransmission;
    return colour;
}
#endif
