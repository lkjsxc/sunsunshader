#version 330 compatibility
#include "/lib/surface.glsl"
in vec4 lodColor;
in vec2 lodLight;
in vec3 worldNormal;
in float emission;
/* RENDERTARGETS: 0,1,2 */
layout(location=0) out vec4 outAlbedo;
layout(location=1) out vec4 outNormalLight;
layout(location=2) out vec4 outMaterial;
void main() {
    // DH supplies one averaged colour per face: coarse albedo, no texture detail.
    outAlbedo = vec4(ss_srgb_to_linear(lodColor.rgb), 1.0);
    outNormalLight = vec4(ss_encode_normal(normalize(worldNormal)), ss_vanilla_light(lodLight));
    outMaterial = vec4(SS_CLASS_LOD, emission, 0.0, 1.0);
}
