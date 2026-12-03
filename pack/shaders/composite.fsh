#version 330 compatibility
#include "/lib/surface.glsl"
#include "/lib/lod/depth.glsl"
#include "/lib/atmosphere.glsl"
#include "/lib/water.glsl"
uniform sampler2D colortex1;
uniform sampler2D colortex2;
in vec2 uv;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 outColor;
void main() {
    // Water, then the only fog pass: after translucents, once per pixel, for
    // the nearest vanilla or DH surface. Geometry programs never apply fog.
    vec3 color = texture(colortex0, uv).rgb;
    SsDepth opaque = ss_scene_depth(uv, true);
    float surfaceClass = floor(texture(colortex2, uv).x + 0.5);
    if (opaque.source == SS_DEPTH_SKY && surfaceClass != SS_CLASS_WATER) {
        // The sky and its clouds already are the far air: camera media only.
        float skyDistance = ss_terrain_limit();
        outColor = vec4(ss_camera_fog(color, color, skyDistance), 1.0);
        return;
    }
    SsDepth front = ss_scene_depth(uv, false);
    vec4 data = texture(colortex1, uv);
    if (surfaceClass == SS_CLASS_WATER && front.source != SS_DEPTH_SKY) {
        color = ss_water(uv, front, opaque, data.zw);
    }
    float eyeHeight = cameraPosition.y + gbufferModelViewInverse[3].y;
    outColor = vec4(ss_fog(color, ss_view_direction(front.view), eyeHeight, data.w), 1.0);
}
