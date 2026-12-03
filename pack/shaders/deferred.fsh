#version 330 compatibility
#include "/lib/surface.glsl"
#include "/lib/lod/depth.glsl"
#include "/lib/lighting.glsl"
/*
const int colortex0Format = RGBA16F;
const int colortex1Format = RGBA16F;
const int colortex2Format = RGBA16F;
*/
uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
in vec2 uv;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 outColor;
void main() {
    vec4 base = texture(colortex0, uv);
    SsDepth depth = ss_scene_depth(uv, true);
    float surfaceClass = floor(texture(colortex2, uv).x + 0.5);
    bool lit = surfaceClass == SS_CLASS_SURFACE || surfaceClass == SS_CLASS_LOD;
    if (depth.source == SS_DEPTH_SKY || !lit) {
        outColor = base;
        return;
    }
    vec4 data = texture(colortex1, uv);
    vec4 material = texture(colortex2, uv);
    vec3 light = ss_surface_light(ss_decode_normal(data.xy), data.zw, material.y);
    outColor = vec4(base.rgb * light, 1.0);
}
