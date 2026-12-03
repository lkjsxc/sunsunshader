#ifndef SUNSUN_WATER_GLSL
#define SUNSUN_WATER_GLSL
#include "/lib/uniforms.glsl"
#include "/lib/surface.glsl"
#include "/lib/lod/depth.glsl"
#include "/lib/sky.glsl"
// Water shaded at its surface in the composite pass (from 4aced69 water.wgsl):
// moving wave normals filtered by pixel footprint, Fresnel, sky and
// screen-space reflection, per-channel absorption over the opaque path
// beneath the surface, and a GGX sun/moon glint. Vanilla and DH water share
// this path: both mark class SS_CLASS_WATER and the depth resolver supplies
// the surface and the bed from whichever projection drew them.

const float SS_TAU = 6.28318531;

// Integer cycles keep motion continuous across the hourly wrap.
float ss_water_phase(float cycles) {
    return SS_TAU * fract((frameTimeCounter / 3600.0) * cycles);
}

float ss_water_footprint(float distance, float facing) {
    return 2.0 * max(distance, 0.001)
        / max(viewHeight * abs(gbufferProjection[1][1]) * max(facing, 0.025), 1.0);
}

// Moving swell slope (xz) of one height field, warped for irregularity.
vec3 ss_water_wave_normal(vec3 world, float footprint) {
    vec2 p = world.xz + cameraPosition.xz;
    vec2 warpX = vec2(0.071, 0.049);
    vec2 warpZ = vec2(-0.037, 0.083);
    vec2 warpPhase = vec2(dot(p, warpX) + ss_water_phase(17.0), dot(p, warpZ) - ss_water_phase(23.0));
    vec2 warped = p + sin(warpPhase) * 2.4;
    vec2 warpGradient = cos(warpPhase) * 2.4;
    vec2 a = vec2(0.27, 0.13);
    vec2 b = vec2(-0.18, 0.43);
    vec2 g = vec2(0.23, -0.11);
    vec2 c = vec2(0.83, 0.37);
    vec2 d = vec2(-0.51, 1.19);
    vec2 e = vec2(1.89, -0.93);
    vec2 f = vec2(-2.31, -1.47);
    vec2 broad = vec2(1.0) - smoothstep(vec2(0.65), vec2(2.2), footprint * vec2(0.300, 0.466));
    float thirdBroad = 1.0 - smoothstep(0.65, 2.2, footprint * 0.255);
    vec2 middle = vec2(1.0) - smoothstep(vec2(0.65), vec2(2.2), footprint * vec2(0.909, 1.295));
    vec2 fine = vec2(1.0) - smoothstep(vec2(0.65), vec2(2.2), footprint * vec2(2.107, 2.738));
    vec2 derivative =
          a * cos(dot(warped, a) + ss_water_phase(173.0)) * 0.205 * broad.x
        + b * cos(dot(warped, b) - ss_water_phase(247.0)) * 0.135 * broad.y
        + g * cos(dot(warped, g) + ss_water_phase(139.0)) * 0.116 * thirdBroad
        + c * cos(dot(warped, c) + ss_water_phase(421.0)) * 0.100 * middle.x
        + d * cos(dot(warped, d) - ss_water_phase(563.0)) * 0.068 * middle.y
        + e * cos(dot(warped, e) + ss_water_phase(817.0)) * 0.014 * fine.x
        + f * cos(dot(warped, f) - ss_water_phase(1009.0)) * 0.010 * fine.y;
    vec2 slope = vec2(
        derivative.x * (1.0 + warpGradient.x * warpX.x) + derivative.y * warpGradient.y * warpZ.x,
        derivative.x * warpGradient.x * warpX.y + derivative.y * (1.0 + warpGradient.y * warpZ.y));
    float fade = 1.0 / (1.0 + length(world) * 0.0015);
    return normalize(vec3(-slope.x * fade, 1.0, -slope.y * fade));
}

// Finer capillary slopes only break the sun response into small highlights.
vec3 ss_water_specular_normal(vec3 world, vec3 normal, float footprint) {
    vec2 p = world.xz + cameraPosition.xz;
    vec2 a = vec2(5.61, 2.27);
    vec2 b = vec2(-3.49, 7.83);
    vec2 filtered = vec2(1.0) - smoothstep(vec2(0.45), vec2(1.50), footprint * vec2(6.052, 8.572));
    vec2 slope = a * cos(dot(p, a) + ss_water_phase(1319.0)) * 0.0041 * filtered.x
        + b * cos(dot(p, b) - ss_water_phase(1777.0)) * 0.0026 * filtered.y;
    float strength = 1.0 / (1.0 + length(world) * 0.0015);
    return normalize(normal + vec3(-slope.x, 0.0, -slope.y) * strength);
}

// Fresnel and reflected radiance share one filtered macronormal whose ray
// stays above the geometric horizon (unresolved visibility).
vec3 ss_water_visible_normal(vec3 view, vec3 waveNormal) {
    if (view.y <= 0.0) return waveNormal;
    float horizontal = length(view.xz);
    vec2 axis = horizontal > 0.000001 ? view.xz / horizontal : vec2(1.0, 0.0);
    vec2 across = vec2(-axis.y, axis.x);
    vec2 slope = -waveNormal.xz / max(waveNormal.y, 0.0001) * 0.55;
    slope *= inversesqrt(1.0 + dot(slope, slope));
    float p = dot(slope, axis);
    float q = dot(slope, across);
    float root = sqrt(max(1.0 - view.y * view.y * q * q, 0.00000001));
    float upper = 0.85 * view.y * (1.0 - q * q) / max(horizontal + root, 0.00000001);
    float positive = max(p, 0.0);
    float visibleP = min(p, 0.0) + positive * upper / max(length(vec2(upper, positive)), 0.00000001);
    vec2 visibleSlope = axis * visibleP + across * q;
    return normalize(vec3(-visibleSlope.x, 1.0, -visibleSlope.y));
}

float ss_water_glitter(vec3 normal, vec3 view, vec3 light, float roughness) {
    float ndl = max(dot(normal, light), 0.0);
    float ndv = max(dot(normal, view), 0.001);
    vec3 halfSum = view + light;
    vec3 halfVector = halfSum / max(length(halfSum), 0.0001);
    float ndh = max(dot(normal, halfVector), 0.0);
    float vdh = max(dot(view, halfVector), 0.0);
    float a2 = roughness * roughness;
    float denominator = ndh * ndh * (a2 - 1.0) + 1.0;
    float distribution = a2 / max(3.14159265 * denominator * denominator, 0.0000001);
    float maskingV = 2.0 * ndv / (ndv + sqrt(a2 + (1.0 - a2) * ndv * ndv));
    float maskingL = 2.0 * ndl / max(ndl + sqrt(a2 + (1.0 - a2) * ndl * ndl), 0.0001);
    float fresnel = 0.0204 + 0.9796 * pow(1.0 - vdh, 5.0);
    return distribution * maskingV * maskingL * fresnel * ndl / max(4.0 * ndv * ndl, 0.0001);
}

uniform sampler2D colortex0;

vec3 ss_water_to_view(vec3 world) {
    return mat3(gbufferModelView) * world;
}

vec2 ss_water_to_uv(vec3 world, out float eyeDepth) {
    vec4 clip = gbufferProjection * vec4(ss_water_to_view(world), 1.0);
    eyeDepth = clip.w;
    return clip.xy / max(abs(clip.w), 0.000001) * 0.5 + 0.5;
}

// Screen-space reflection of opaque terrain: coarse march, then bisection.
// A miss falls back to the sky. Returns rgb and confidence.
vec4 ss_water_ssr(vec3 origin, vec3 direction, float surfaceY) {
    const int steps = 20;
    const float reach = 96.0;
    float lastT = 0.12;
    float lastDelta = -1.0;
    for (int i = 0; i < steps; i++) {
        float fraction = (float(i) + 1.0) / float(steps);
        float t = 0.15 + fraction * fraction * reach;
        float eyeDepth;
        vec2 uv = ss_water_to_uv(origin + direction * t, eyeDepth);
        if (eyeDepth <= 0.001 || any(lessThanEqual(uv, vec2(0.002))) || any(greaterThanEqual(uv, vec2(0.998)))) break;
        SsDepth scene = ss_scene_depth(uv, true);
        if (scene.source == SS_DEPTH_SKY) { lastDelta = -1.0; lastT = t; continue; }
        float delta = eyeDepth - (-scene.view.z);
        if (delta > 0.0 && lastDelta <= 0.0) {
            float nearT = lastT;
            float farT = t;
            vec2 hitUv = uv;
            float hitGap = delta;
            SsDepth hit = scene;
            for (int j = 0; j < 4; j++) {
                float middle = (nearT + farT) * 0.5;
                float qDepth;
                vec2 quv = ss_water_to_uv(origin + direction * middle, qDepth);
                SsDepth q = ss_scene_depth(quv, true);
                float gap = q.source == SS_DEPTH_SKY ? -1.0 : qDepth - (-q.view.z);
                if (gap > 0.0) { farT = middle; hitUv = quv; hitGap = gap; hit = q; }
                else nearT = middle;
            }
            // A depth discontinuity is not a wall behind its silhouette.
            float thickness = 0.18 + farT * 0.012;
            float agreement = 1.0 - smoothstep(thickness * 0.30, thickness, hitGap);
            float edge = min(min(hitUv.x, 1.0 - hitUv.x), min(hitUv.y, 1.0 - hitUv.y));
            // The bed under the water is in the opaque depth: only geometry
            // above the surface is a reflected bank.
            float aboveWater = smoothstep(-0.04, 0.18, hit.world.y - surfaceY);
            float fade = smoothstep(0.015, 0.11, edge) * (1.0 - smoothstep(reach * 0.68, reach, farT)) * aboveWater;
            if (hit.source != SS_DEPTH_SKY && agreement * fade > 0.001) {
                return vec4(texture(colortex0, hitUv).rgb, agreement * fade);
            }
            return vec4(0.0);
        }
        lastDelta = delta;
        lastT = t;
    }
    return vec4(0.0);
}

// front: the water surface (translucent depth); opaque: what lies beneath.
// light = (block, sky) levels of the water surface.
vec3 ss_water(vec2 uv, SsDepth front, SsDepth opaque, vec2 light) {
    vec3 view = -normalize(front.world);
    float footprint = ss_water_footprint(front.distance, view.y);
    vec3 normal = ss_water_wave_normal(front.world, footprint);
    vec3 reflectionNormal = ss_water_visible_normal(view, normal);
    float facing = clamp(dot(reflectionNormal, view), 0.0, 1.0);
    float fresnel = 0.0204 + 0.9796 * pow(1.0 - facing, 5.0);

    bool bedFound = opaque.source != SS_DEPTH_SKY;
    float thickness = bedFound ? clamp(length(opaque.world - front.world), 0.0, 64.0) : 48.0;
    // A vanishing water column transmits its actual bank without a hard
    // reflected line: scene depth, not a painted shoreline.
    float shore = smoothstep(0.015, 0.32, thickness);
    vec2 slopeView = (ss_water_to_view(normal - vec3(0.0, 1.0, 0.0))).xy;
    vec2 shift = slopeView * min(thickness * 0.012, 0.060) * shore / (1.0 + front.distance * 0.018);
    vec2 refractedUv = clamp(uv + shift, vec2(0.001), vec2(0.999));
    SsDepth moved = ss_scene_depth(refractedUv, true);
    if (moved.source == SS_DEPTH_SKY || moved.distance <= front.distance + 0.035) {
        refractedUv = uv;
    } else {
        opaque = moved;
        thickness = clamp(length(opaque.world - front.world), 0.0, 64.0);
        bedFound = true;
    }

    vec3 bed = texture(colortex0, refractedUv).rgb;
    float skyReach = smoothstep(0.025, 0.80, light.y);
    float day = ss_daylight();
    if (bedFound) {
        vec3 worldBed = opaque.world + cameraPosition;
        float pathFade = exp(-thickness * 0.22) * smoothstep(0.04, 0.45, thickness);
        float waveA = sin(dot(worldBed.xz, vec2(1.72, 1.13)) + ss_water_phase(441.0));
        float waveB = sin(dot(worldBed.xz, vec2(-1.21, 2.06)) - ss_water_phase(361.0));
        // A small moving bed modulation, not a claim of focused-light transport.
        float caustic = pow(max(1.0 - abs(waveA + waveB) * 0.75, 0.0), 8.0);
        bed *= 1.0 + caustic * pathFade * skyReach * day * 0.32;
    }

    vec3 attenuation = exp(-vec3(0.205, 0.064, 0.030) * thickness);
    float waterLight = skyReach * (0.855 * day + 0.035 * ss_moonlight()) + 0.30 * pow(clamp(light.x, 0.0, 1.0), 2.35);
    vec3 scatter = vec3(0.006, 0.066, 0.145) * waterLight;
    vec3 transmission = bed * attenuation + scatter * (vec3(1.0) - attenuation);

    vec3 direction = reflect(-view, reflectionNormal);
    float openSky = smoothstep(0.025, 0.60, light.y);
    // Unresolved swell scatters the reflected ray: widen the cloud cone with it.
    float pixelAngle = 2.0 / max(viewHeight * abs(gbufferProjection[1][1]), 1.0);
    float cone = pixelAngle * (2.0 + 6.0 * smoothstep(0.2, 1.4, footprint));
    vec3 reflected = ss_sky_clouds(direction, true, cone) * openSky;
    // Beyond the pixel footprint's resolving power the swell is unresolved:
    // a traced bank would crawl, so the filtered sky carries the reflection.
    float resolved = 1.0 - smoothstep(0.35, 1.4, footprint);
    if (resolved > 0.0) {
        vec4 hit = ss_water_ssr(front.world + reflectionNormal * 0.055, direction, front.world.y);
        reflected = mix(reflected, hit.rgb, hit.a * resolved);
    }

    float unresolved = smoothstep(0.08, 1.8, footprint);
    float roughness = 0.060 + rainStrength * 0.028 + unresolved * 0.045;
    vec3 specularNormal = ss_water_specular_normal(front.world, normal, footprint);
    float sunGlint = ss_water_glitter(specularNormal, view, ss_sun_direction(), roughness);
    float sunSkirt = ss_water_glitter(normal, view, ss_sun_direction(), roughness * 1.8 + 0.035);
    vec3 solar = (sunGlint * 0.82 + sunSkirt * 0.34) * ss_sun_color() * day * (1.0 - rainStrength * 0.85);
    vec3 lunar = ss_water_glitter(specularNormal, view, ss_moon_direction(), roughness + 0.025)
        * vec3(0.24, 0.37, 0.62) * ss_moonlight() * 0.36;
    vec3 base = mix(transmission, reflected, fresnel * shore);
    vec3 direct = (solar + lunar) * skyReach * shore;
    // Compress the sparkle into the remaining headroom so a large GGX peak
    // keeps gradation instead of becoming a solid oval.
    float headroom = max(1.0 - max(base.x, max(base.y, base.z)), 0.0);
    float directPeak = max(direct.x, max(direct.y, direct.z));
    vec3 color = base + direct * (headroom / max(headroom + directPeak, 0.000001));
    return ss_world_bound(max(color, vec3(0.0)));
}
#endif
