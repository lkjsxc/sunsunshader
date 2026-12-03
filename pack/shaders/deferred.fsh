#version 330 compatibility
#include "/lib/surface.glsl"
#include "/lib/lod/depth.glsl"
#include "/lib/lighting.glsl"
#include "/lib/atmosphere.glsl"
#include "/lib/shadow.glsl"
#include "/lib/contact.glsl"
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
    SsDepth depth = ss_scene_depth(uv, true);
    vec4 base = texture(colortex0, uv);
    vec4 material = texture(colortex2, uv);
    float surfaceClass = floor(material.x + 0.5);
    if (depth.source == SS_DEPTH_SKY) {
        // Translucents drawn after deferred blend over this sky.
        vec3 sky = ss_sky(depth.world);
        if (surfaceClass == SS_CLASS_SKY_RADIANCE) sky = mix(sky, base.rgb, clamp(material.a, 0.0, 1.0));
        outColor = vec4(sky, 1.0);
        return;
    }
    if (surfaceClass != SS_CLASS_SURFACE && surfaceClass != SS_CLASS_LOD) {
        outColor = base;
        return;
    }
    vec4 data = texture(colortex1, uv);
    vec3 normal = ss_decode_normal(data.xy);
    vec3 shadow = depth.distance < shadowDistance ? ss_shadow_visibility(depth.world, normal, gl_FragCoord.xy) : vec3(1.0);
    vec3 color = ss_shade(base.rgb, normal, data.zw, material.y, shadow);
    // Emitters keep their own light; contact shading only dims receivers.
    if (material.y <= 0.01 && depth.distance < 160.0) color *= ss_contact_occlusion(uv, depth, normal);
    outColor = vec4(color, 1.0);
}
