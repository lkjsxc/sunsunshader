#ifndef SUNSUN_SHADOW_GLSL
#define SUNSUN_SHADOW_GLSL
#include "/lib/uniforms.glsl"
// Directional shadow visibility (from 4aced69 shadows.wgsl): normal-offset
// receiver, blocker search for a finite solar disc, rotated-disk PCF over the
// opaque and the all-geometry maps, and tinted transmission through
// translucent casters. One orthographic map follows the shadow light (sun by
// day, moon by night); beyond its edge the result fades to fully visible.
const int shadowMapResolution = 2048;
const float shadowDistance = 128.0;
uniform sampler2D shadowtex0;   // all casters
uniform sampler2D shadowtex1;   // opaque casters
uniform sampler2D shadowcolor0; // rgb tint, a coverage of the nearest caster
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
uniform vec3 shadowLightPosition;

vec3 ss_shadow_light_direction() {
    return normalize(mat3(gbufferModelViewInverse) * shadowLightPosition);
}

float ss_shadow_noise(vec2 pixel) {
    return fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
}

vec2 ss_shadow_disk(int index, int count, float turn) {
    float radius = sqrt((float(index) + 0.5) / float(count));
    float angle = float(index) * 2.39996323 + turn;
    return vec2(cos(angle), sin(angle)) * radius;
}

float ss_shadow_edge(vec3 p) {
    if (p.z <= 0.0 || p.z >= 1.0) return 0.0;
    float edge = max(abs(p.x * 2.0 - 1.0), abs(p.y * 2.0 - 1.0));
    return 1.0 - smoothstep(0.82, 0.99, edge);
}

vec3 ss_shadow_position(vec3 feet) {
    vec4 view = shadowModelView * vec4(feet, 1.0);
    return (shadowProjection * view).xyz * 0.5 + 0.5;
}

float ss_shadow_compare(sampler2D map, vec2 uv, float depth) {
    ivec2 pixel = clamp(ivec2(uv * float(shadowMapResolution)), ivec2(0), ivec2(shadowMapResolution - 1));
    return texelFetch(map, pixel, 0).r < depth ? 0.0 : 1.0;
}

// feet: camera-relative world position (blocks). Returns colour visibility of
// the shadow light, 1 where lit.
vec3 ss_shadow_visibility(vec3 feet, vec3 normal, vec2 pixel) {
    vec3 lightDirection = ss_shadow_light_direction();
    float facing = clamp(dot(normal, lightDirection), 0.0, 1.0);
    float side = float(shadowMapResolution);
    float texel = 1.0 / side;
    float centerTexel = 2.0 * shadowDistance / side; // blocks per texel
    float bias = max(centerTexel * (0.20 + 0.55 * (1.0 - facing)), 0.012);
    vec3 shifted = feet + normal * bias + lightDirection * bias * 0.35;
    vec3 p = ss_shadow_position(shifted);
    float edge = ss_shadow_edge(p);
    if (edge <= 0.0) return vec3(1.0);

    float turn = ss_shadow_noise(pixel) * 6.2831853;
    float depthScale = max(0.5 * abs(shadowProjection[2][2]), 0.00001);
    float radius = texel * 0.65;
    const int searchCount = 8;
    float blockers = 0.0;
    float blockerSum = 0.0;
    for (int i = 0; i < searchCount; i++) {
        vec2 uv = p.xy + ss_shadow_disk(i, searchCount, turn) * (texel * 4.0);
        ivec2 at = clamp(ivec2(uv * side), ivec2(0), ivec2(shadowMapResolution - 1));
        float depth = texelFetch(shadowtex1, at, 0).r;
        if (depth < p.z && depth < 0.99999) {
            blockers += 1.0;
            blockerSum += depth;
        }
    }
    if (blockers > 0.0) {
        float separation = max(p.z - blockerSum / blockers, 0.0) / depthScale;
        float uvPerBlock = 1.0 / (2.0 * shadowDistance);
        // A finite solar disc: separation broadens the penumbra.
        radius = clamp(uvPerBlock * separation * 0.0093 + texel * 0.6, texel * 0.6, texel * 10.0);
    }

    const int count = 12;
    float opaqueVisibility = 0.0;
    float clearVisibility = 0.0;
    for (int i = 0; i < count; i++) {
        vec2 uv = p.xy + ss_shadow_disk(i, count, turn) * radius;
        opaqueVisibility += ss_shadow_compare(shadowtex1, uv, p.z);
        clearVisibility += ss_shadow_compare(shadowtex0, uv, p.z);
    }
    opaqueVisibility /= float(count);
    clearVisibility /= float(count);

    ivec2 center = clamp(ivec2(p.xy * side), ivec2(0), ivec2(shadowMapResolution - 1));
    vec4 filterColor = texelFetch(shadowcolor0, center, 0);
    vec3 transmission = mix(vec3(1.0), clamp(filterColor.rgb, vec3(0.02), vec3(1.0)), min(filterColor.a, 0.9));
    // Visibility is absolute in each map: translucent casters only tint what
    // the opaque map leaves lit.
    float clear = min(opaqueVisibility, clearVisibility);
    vec3 filtered = vec3(clear) + transmission * (opaqueVisibility - clear);
    return mix(vec3(1.0), filtered, edge);
}

#endif
