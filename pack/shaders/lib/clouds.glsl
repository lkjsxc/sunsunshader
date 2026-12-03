#ifndef SUNSUN_CLOUDS_GLSL
#define SUNSUN_CLOUDS_GLSL
#include "/lib/atmosphere.glsl"
// Layered volumetric cumulus and a high cirrus sheet (from 4aced69
// clouds.wgsl). Analytic ellipsoid supports keep silhouettes continuous;
// world-space erosion breaks their edges. Transport is Beer-Lambert extinction
// along the ray with solar columns at two optical depths. Water uses the
// same volumes with a shorter, cone-filtered traversal. Deferred sky and
// water reflections share the implementation on both graphics routes.
// Not ported: cloud shadows on the ground and the rain stratus deck (heavy rain
// instead thickens and darkens the cumulus).

const float SS_CUMULUS_CELL = 680.0;
const float SS_CUMULUS_BOTTOM = 164.0;
const float SS_CUMULUS_BASE = 187.0;
const float SS_CUMULUS_TOP = 760.0;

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

int ss_cumulus_count(vec4 seed, float growth) {
    return 3 + int(seed.x > 0.18) + int(seed.x > 0.57) + int(growth > 0.76);
}

SsCumulusLobe ss_cumulus_lobe(ivec2 cell, vec4 seed, int index, float growth) {
    vec3 random = vec3(ss_hash3(ivec3(cell, 397 + index * 71)),
        ss_hash3(ivec3(cell, 433 + index * 113)),
        ss_hash3(ivec3(cell, 487 + index * 181)));
    vec3 centre = vec3((vec2(cell) + 0.5) * SS_CUMULUS_CELL, 0.0).xzy;
    vec2 jitter = (seed.xy - 0.5) * 114.0;
    float scale = 0.65 + seed.w * 0.58;
    float verticalScale = mix(0.45, 1.25, growth);
    vec2 axis = normalize(seed.xy - 0.5 + vec2(0.001, 0.0));
    vec2 offset = vec2(0.0);
    // A flat common skirt, then rising lobes which overlap it and each other.
    vec3 radius = vec3(201.0, 82.0, 172.0);
    float lift = 0.32;
    if (index == 1) { offset = vec2(-115.0, -26.0); radius = vec3(143.0, 120.0, 134.0); lift = 0.69; }
    if (index == 2) { offset = vec2(22.0, 14.0); radius = vec3(153.0, 163.0, 149.0); lift = 0.87; }
    if (index == 3) { offset = vec2(121.0, -65.0); radius = vec3(120.0, 105.0, 132.0); lift = 0.63; }
    if (index == 4) { offset = vec2(67.0, 49.0); radius = vec3(97.0, 138.0, 90.0); lift = 1.64; }
    if (index == 5) { offset = vec2(-44.0, 54.0); radius = vec3(76.0, 119.0, 94.0); lift = 1.52; }
    offset += (random.xz - 0.5) * 42.0;
    vec2 turned = vec2(offset.x * axis.x - offset.y * axis.y,
        offset.x * axis.y + offset.y * axis.x) * scale + jitter;
    radius *= scale * (0.78 + random * 0.42);
    float widthScale = mix(1.0, 0.93, growth);
    radius *= vec3(widthScale, 1.0, widthScale);
    radius.y *= (0.72 + seed.y * 0.58) * verticalScale;
    // Every support stays inside its traversal cell, jitter included.
    float cellLimit = SS_CUMULUS_CELL * 0.5 - 3.0;
    radius.x = min(radius.x, cellLimit - abs(turned.x));
    radius.z = min(radius.z, cellLimit - abs(turned.y));
    float base = SS_CUMULUS_BASE;
    radius.y = min(radius.y, (SS_CUMULUS_TOP - 4.0 - base) / (1.0 + lift));
    return SsCumulusLobe(centre + vec3(turned.x, base + lift * radius.y, turned.y),
        radius, base, 5.0 + random.x * 6.0);
}

// Reflection rays carry a cone: widen the lobe to the cone's footprint while
// keeping its density integral, so distant reflected clouds do not crawl.
SsCumulusLobe ss_cumulus_cone_lobe(SsCumulusLobe lobe, ivec2 cell, vec3 origin, vec3 ray, float angularDiameter) {
    float distance = max(dot(lobe.centre - origin, ray), 0.0);
    float diameter = distance * angularDiameter;
    vec3 added = (7.0 / 16.0) * diameter * diameter * max(vec3(1.0) - ray * ray, vec3(0.0));
    vec2 cellCentre = (vec2(cell) + 0.5) * SS_CUMULUS_CELL;
    vec2 horizontalLimit = vec2(SS_CUMULUS_CELL * 0.5 - 3.0) - abs(lobe.centre.xz - cellCentre);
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
vec3 ss_cumulus_billow_coordinate(vec3 point) {
    return point * 0.022 + vec3(17.1, 3.7, 41.3);
}

float ss_cumulus_density(SsCumulusLobe lobe, vec3 point, float footprint) {
    vec3 local = (point - lobe.centre) / lobe.radius;
    float support = 1.0 - dot(local, local);
    if (support <= 0.0) return 0.0;
    float broadWeight = 1.0 - smoothstep(10.0, 36.0, footprint);
    float broad = 0.5;
    if (broadWeight > 0.001) broad = mix(0.5, ss_noise3(ss_cumulus_billow_coordinate(point)), broadWeight);
    float fineWeight = 1.0 - smoothstep(4.0, 13.0, footprint);
    float fine = 0.5;
    if (fineWeight > 0.001) fine = mix(0.5, ss_noise3(point * 0.075 + vec3(31.7, 11.3, 7.9)), fineWeight);
    float billow = 1.0 - abs(2.0 * broad - 1.0);
    float higher = smoothstep(lobe.base + 55.0, lobe.base + 190.0, point.y);
    float erosion = mix(0.31, 0.10, billow) + (0.5 - fine) * mix(0.26, 0.48, higher);
    if (footprint < 5.0) {
        float fringe = ss_noise3(point * 0.200 + vec3(9.1, 53.7, 2.3));
        erosion += (0.5 - fringe) * 0.14 * (1.0 - smoothstep(1.5, 5.0, footprint));
    }
    float feather = smoothstep(0.0, lobe.feather, point.y - lobe.base);
    return max(support - clamp(erosion, 0.015, 0.49), 0.0) * feather;
}

vec3 ss_cumulus_eroded_chord(SsCumulusLobe lobe, vec3 origin, vec3 ray, float start, float finish,
        int sampleCap, float angularCone) {
    vec3 chord = ss_cumulus_chord(lobe, origin, ray, start, finish);
    if (chord.z <= 0.0001) return chord;
    // Beyond the billow scale, retain the analytic mass and its silhouette
    // with an average erosion fraction. The smooth blend covers the change
    // in sampling as a cloud recedes.
    float coarse = smoothstep(2050.0, 3650.0, chord.x);
    float coarseMass = chord.z * 0.62;
    if (coarse >= 1.0) return vec3(chord.xy, coarseMass);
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
    return vec3(chord.xy, mix(mass, coarseMass, coarse));
}

vec3 ss_cumulus_origin(vec3 world) {
    vec2 wind = ss_periodic_drift(vec2(0.29, 0.11));
    return world - vec3(wind.x, 0.0, wind.y);
}

// The erosion field supplies the slope toward the light as well as density.
// A neighboring crest reduces direct light in the crease below it.
float ss_cumulus_billow_light(vec3 point, vec3 light, float footprint) {
    float resolved = 1.0 - smoothstep(4.0, 21.0, footprint);
    if (resolved <= 0.0) return 1.0;
    vec3 at = ss_cumulus_billow_coordinate(point);
    float here = ss_noise3(at);
    float ahead = ss_noise3(at + light * 0.37);
    float crest = max(here - ahead, 0.0);
    float crease = max(ahead - here, 0.0);
    float relief = clamp(0.96 + 0.64 * crest - 1.28 * crease, 0.55, 1.2);
    return mix(1.0, relief, resolved);
}

vec3 ss_cumulus_scatter(float height, float lit, float scattered, vec3 ambient,
        vec3 sunColour, vec3 moonColour, float dusk) {
    float aboveFloor = smoothstep(0.025, 0.19, height);
    float crown = smoothstep(0.16, 0.84, height);
    vec3 baseLight = ambient * vec3(0.36, 0.41, 0.50) + sunColour * (scattered * 0.22);
    vec3 bodyLight = ambient * mix(0.67, 1.65, crown)
        + sunColour * (lit * mix(0.72, 1.29, crown) + scattered);
    return mix(baseLight, bodyLight, aboveFloor) + moonColour * (0.15 + lit * 0.85)
        + sunColour * dusk * height * 0.08;
}

// Cumulus transport along one ray. `air` is the clear sky colour in that
// direction (distant clouds dissolve into it). `reflected` selects the short
// cone-filtered traversal used by water.
vec3 ss_cumulus_transport(vec3 ray, vec3 behind, vec3 air, vec3 originWorld,
                          bool reflected, float angularCone, out float transmission) {
    transmission = 1.0;
    vec3 origin = ss_cumulus_origin(originWorld);
    int count = 14;
    float range = 6100.0;
    int sampleCap = 2;
    if (reflected) { count = 7; range = 2600.0; }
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
    float forward = pow(max(dot(ray, sunDir), 0.0), 20.0);
    float dusk = (1.0 - smoothstep(0.02, 0.30, sunDir.y)) * sunlit;
    ivec2 cell = ivec2(floor((origin + ray * (start + 0.001)).xz / SS_CUMULUS_CELL));
    ivec2 direction = ivec2(ray.x >= 0.0 ? 1 : -1, ray.z >= 0.0 ? 1 : -1);
    vec2 crossingStep = SS_CUMULUS_CELL / max(abs(ray.xz), vec2(0.000001));
    vec2 boundary = (vec2(cell) + vec2(direction.x > 0 ? 1.0 : 0.0, direction.y > 0 ? 1.0 : 0.0)) * SS_CUMULUS_CELL;
    vec2 slope = vec2(abs(ray.x) > 0.000001 ? ray.x : 0.000001, abs(ray.z) > 0.000001 ? ray.z : 0.000001);
    vec2 crossing = (boundary - origin.xz) / slope;
    vec3 radiance = vec3(0.0);
    for (int c = 0; c < 14; c++) {
        if (c >= count || start >= finish || transmission < 0.012) break;
        vec4 seed = ss_cumulus_seed(cell);
        if (seed.z >= 0.21) {
            float mass = 0.0;
            float weightedNear = 0.0;
            float weightedFar = 0.0;
            SsCumulusLobe litLobes[6];
            float lightMassScale[6];
            float weightedResolved = 0.0;
            float weightedBulkDepth = 0.0;
            // Most development stays in the low field. A minority of cells
            // grows a second tier of overlapping congestus lobes.
            float growth = smoothstep(0.63, 0.92, ss_hash3(ivec3(cell, 617)));
            int lobes = ss_cumulus_count(seed, growth);
            bool needsBulkLight = reflected || min(finish, min(crossing.x, crossing.y)) > 2450.0;
            for (int i = 0; i < 6; i++) {
                if (i >= lobes) break;
                SsCumulusLobe original = ss_cumulus_lobe(cell, seed, i, growth);
                SsCumulusLobe lobe = original;
                if (reflected) lobe = ss_cumulus_cone_lobe(original, cell, origin, ray, angularCone);
                vec3 chord = ss_cumulus_eroded_chord(lobe, origin, ray, start, finish, sampleCap, angularCone);
                float normalization = ss_cumulus_cone_mass(original, lobe);
                float filteredMass = chord.z * normalization;
                mass += filteredMass;
                weightedNear += mix(chord.x, chord.y, 0.23) * filteredMass;
                weightedFar += mix(chord.x, chord.y, 0.72) * filteredMass;
                litLobes[i] = lobe;
                lightMassScale[i] = normalization * 0.72;
                if (needsBulkLight && filteredMass > 0.0001) {
                    if (reflected) weightedResolved += filteredMass * smoothstep(0.30, 0.90, normalization);
                    vec3 lightAxis = light / original.radius;
                    float meanColumn = (8.0 / 15.0) / sqrt(dot(lightAxis, lightAxis));
                    weightedBulkDepth += filteredMass * meanColumn * (0.023 * 0.72);
                }
            }
            if (mass > 0.001) {
                vec2 distance = vec2(weightedNear, weightedFar) / mass;
                float resolved = reflected ? clamp(weightedResolved / mass, 0.0, 1.0)
                    : 1.0 - smoothstep(2450.0, 4000.0, distance.x);
                float opticalDepth = mass * 0.032 * (1.0 + rain * 0.6);
                float frontTransmission = exp(-opticalDepth * 0.55);
                float totalOpacity = 1.0 - exp(-opticalDepth);
                float backWeight = totalOpacity - (1.0 - frontTransmission);
                vec3 point = origin + ray * distance.x;
                vec3 rear = origin + ray * distance.y;
                float nearColumn = 0.0;
                float farColumn = 0.0;
                // Once the front has extinguished the rear, a rear sun
                // query cannot contribute appreciable radiance.
                float rearWeight = backWeight * smoothstep(0.02, 0.08, backWeight);
                bool shadeRear = !reflected && rearWeight > 0.0 && resolved > 0.0;
                if (resolved > 0.001) {
                    for (int i = 0; i < 6; i++) {
                        if (i >= lobes) break;
                        SsCumulusLobe lobe = litLobes[i];
                        nearColumn += ss_cumulus_chord(lobe, point, light, 0.0, 1200.0).z * lightMassScale[i];
                        if (shadeRear) {
                            farColumn += ss_cumulus_chord(lobe, rear, light, 0.0, 1200.0).z * lightMassScale[i];
                        }
                    }
                }
                float lit = exp(-nearColumn * 0.023);
                // A broader, dimmer scattering term gives optically thick
                // towers reflected light from their sunlit sides.
                float scattered = exp(-nearColumn * 0.0048) * 0.17;
                if (needsBulkLight && resolved < 1.0) {
                    float bulkDepth = max(weightedBulkDepth / mass, 0.0001);
                    float bulkLight = (1.0 - exp(-bulkDepth)) / bulkDepth;
                    lit = mix(bulkLight, lit, resolved);
                    scattered = mix(exp(-bulkDepth * 0.20) * 0.17, scattered, resolved);
                }
                lit *= ss_cumulus_billow_light(point, light, distance.x * angularCone);
                float height = clamp((point.y - SS_CUMULUS_BASE) / 320.0, 0.0, 1.0);
                float thinRim = exp(-mass * 0.064) * (1.0 - exp(-mass * 0.30));
                vec3 source = ss_cumulus_scatter(height, lit, scattered, ambient, sunColour, moonColour, dusk)
                    + sunColour * (1.8 * forward * thinRim * resolved) * (0.31 + 0.69 * sqrt(lit));
                if (shadeRear) {
                    float rearLit = exp(-farColumn * 0.023);
                    float rearHeight = clamp((rear.y - SS_CUMULUS_BASE) / 320.0, 0.0, 1.0);
                    vec3 rearSource = ss_cumulus_scatter(rearHeight, rearLit, exp(-farColumn * 0.0048) * 0.17,
                        ambient, sunColour, moonColour, dusk);
                    source = mix(source, rearSource, resolved * rearWeight / max(totalOpacity, 0.001));
                }
                float airMix = 1.0 - exp(-max(distance.x - 850.0, 0.0) / 4100.0);
                float fade = 1.0 - smoothstep(range * 0.72, range, distance.x);
                float opacity = totalOpacity * fade;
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
    float distance = (840.0 - originWorld.y) / ray.y;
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
    vec3 sunDir = ss_sun_direction();
    float twilight = smoothstep(-0.23, 0.05, sunDir.y);
    float forward = pow(max(dot(ray, sunDir), 0.0), 8.0);
    transmission = 1.0 - amount;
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
