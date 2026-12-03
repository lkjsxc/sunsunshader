#version 330 compatibility
#include "/lib/surface.glsl"
in vec4 lodColor;
in vec2 lodLight;
in vec3 worldNormal;
/* RENDERTARGETS: 0,1,2 */
layout(location=0) out vec4 outColor;
layout(location=1) out vec4 outNormalLight;
layout(location=2) out vec4 outMaterial;
void main() {
    // Distant water is shaded in composite like vanilla water, from the DH
    // depth beneath it (lib/water.glsl); it adds no colour here.
    outColor = vec4(0.0);
    outNormalLight = vec4(ss_encode_normal(normalize(worldNormal)), ss_vanilla_light(lodLight));
    outMaterial = vec4(SS_CLASS_WATER, 0.0, 0.0, 1.0);
}
