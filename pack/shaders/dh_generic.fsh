#version 330 compatibility
#include "/lib/surface.glsl"
in vec4 vertexColor;
/* RENDERTARGETS: 0,2 */
layout(location=0) out vec4 outColor;
layout(location=1) out vec4 outMaterial;
void main() {
    // The colour already carries the time of day: keep it as radiance.
    outColor = vec4(ss_srgb_to_linear(vertexColor.rgb), vertexColor.a);
    outMaterial = vec4(SS_CLASS_SKY_RADIANCE, 0.0, 0.0, vertexColor.a);
}
