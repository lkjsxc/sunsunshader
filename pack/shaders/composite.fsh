#version 330 compatibility
#include "/lib/surface.glsl"
#include "/lib/lod/depth.glsl"
#include "/lib/atmosphere.glsl"
uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
in vec2 uv;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 outColor;
void main() {
    // The only fog pass: after translucents, once per pixel, for the nearest
    // vanilla or DH surface. Geometry programs never apply fog themselves.
    vec3 color = texture(colortex0, uv).rgb;
    SsDepth opaque = ss_scene_depth(uv, true);
    bool skyRadiance = floor(texture(colortex2, uv).x + 0.5) == SS_CLASS_SKY_RADIANCE;
    if (opaque.source == SS_DEPTH_SKY || skyRadiance) {
        // Sky and clouds already are the far air: camera media only.
        float skyDistance = ss_terrain_limit();
        outColor = vec4(ss_camera_fog(color, color, skyDistance), 1.0);
        return;
    }
    SsDepth front = ss_scene_depth(uv, false);
    float skyLight = texture(colortex1, uv).w;
    outColor = vec4(ss_fog(color, front.world, skyLight), 1.0);
}
