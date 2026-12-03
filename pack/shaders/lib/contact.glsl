#ifndef SUNSUN_CONTACT_GLSL
#define SUNSUN_CONTACT_GLSL
#include "/lib/lod/depth.glsl"
// Screen-space contact integral (from 4aced69 air.wgsl): nearby geometry above
// the surface normal removes part of its diffuse fill. Fixed world-scale taps,
// no frame jitter. Returns a radiance multiplier in 0.5..1.

uniform mat4 gbufferProjection;
uniform float viewWidth;
uniform float viewHeight;

float ss_contact_occlusion(vec2 uv, SsDepth surface, vec3 normal) {
    float viewDepth = max(surface.distance, 0.25);
    float pixelsPerBlock = gbufferProjection[1][1] * viewHeight * 0.5 / viewDepth;
    vec2 resolution = vec2(viewWidth, viewHeight);
    const int count = 12;
    float integral = 0.0;
    for (int i = 0; i < count; i++) {
        float angle = float(i) * 2.39996323 + 0.41;
        float reach = (i & 1) != 0 ? 1.05 : 0.38;
        float radius = clamp(pixelsPerBlock * reach, 1.5, 28.0);
        vec2 tap = clamp(uv + vec2(cos(angle), sin(angle)) * radius / resolution, vec2(0.001), vec2(0.999));
        SsDepth other = ss_scene_depth(tap, true);
        if (other.source == SS_DEPTH_SKY) continue;
        vec3 delta = other.world - surface.world;
        float distance = length(delta);
        float elevation = max(dot(normal, delta / max(distance, 0.001)) - 0.07, 0.0);
        float range = (1.0 - smoothstep(0.35, 1.65, distance)) * smoothstep(0.025, 0.10, distance);
        integral += elevation * range;
    }
    return clamp(1.0 - integral * (1.65 / float(count)), 0.50, 1.0);
}
#endif
