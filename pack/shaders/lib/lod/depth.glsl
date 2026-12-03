#ifndef SUNSUN_LOD_DEPTH_GLSL
#define SUNSUN_LOD_DEPTH_GLSL
// Projection-aware scene depth for full-screen passes. Vanilla and DH depth use
// different projections; each is reconstructed with its own inverse into view
// space (blocks) before any comparison. Raw normalized depths never compare.
#include "/lib/uniforms.glsl"
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
#ifdef DISTANT_HORIZONS
uniform sampler2D dhDepthTex0;
uniform sampler2D dhDepthTex1;
uniform mat4 dhProjectionInverse;
#endif

const int SS_DEPTH_SKY = 0;
const int SS_DEPTH_NEAR = 1;
const int SS_DEPTH_LOD = 2;

struct SsDepth {
    int source;     // SS_DEPTH_*
    vec3 view;      // view-space position in blocks (sky: unit direction)
    vec3 world;     // world-axis position relative to cameraPosition (sky: direction)
    float distance; // blocks along the ray (sky: 0)
};

vec3 ss_view_direction(vec3 view) {
    return mat3(gbufferModelViewInverse) * view;
}

vec3 ss_unproject(mat4 inverseProjection, vec2 uv, float depth) {
    vec4 p = inverseProjection * vec4(vec3(uv, depth) * 2.0 - 1.0, 1.0);
    return p.xyz / p.w;
}

// The vanilla pass overwrites DH colour wherever it drew, so a valid vanilla
// depth owns the pixel; DH depth is consulted only where vanilla saw sky.
// opaque=true reads the opaque-only layers (depthtex1 / dhDepthTex1).
SsDepth ss_scene_depth(vec2 uv, bool opaque) {
    SsDepth d;
    float near = opaque ? texture(depthtex1, uv).r : texture(depthtex0, uv).r;
    if (near < 1.0) {
        d.source = SS_DEPTH_NEAR;
        d.view = ss_unproject(gbufferProjectionInverse, uv, near);
    } else {
        d.source = SS_DEPTH_SKY;
#ifdef DISTANT_HORIZONS
        float far = opaque ? texture(dhDepthTex1, uv).r : texture(dhDepthTex0, uv).r;
        if (far < 1.0) {
            d.source = SS_DEPTH_LOD;
            d.view = ss_unproject(dhProjectionInverse, uv, far);
        }
#endif
    }
    if (d.source == SS_DEPTH_SKY) {
        d.view = normalize(ss_unproject(gbufferProjectionInverse, uv, 1.0));
        d.world = ss_view_direction(d.view);
        d.distance = 0.0;
    } else {
        // The inverse view's translation returns positions to the same
        // cameraPosition origin used by the shadow map and world-space water.
        d.world = (gbufferModelViewInverse * vec4(d.view, 1.0)).xyz;
        d.distance = length(d.view);
    }
    return d;
}
#endif
