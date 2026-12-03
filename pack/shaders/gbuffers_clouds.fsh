#version 330 compatibility
#include "/lib/surface.glsl"
in vec2 texCoord;
in vec4 vertexColor;
uniform sampler2D gtexture;
/* RENDERTARGETS: 0,2 */
layout(location=0) out vec4 outColor;
layout(location=1) out vec4 outMaterial;
void main() {
    // Vanilla colour already carries the time of day: keep it as radiance.
    vec4 color = texture(gtexture, texCoord) * vertexColor;
    if (color.a < 0.01) discard;
    outColor = vec4(ss_srgb_to_linear(color.rgb), color.a);
    outMaterial = vec4(SS_CLASS_SKY_RADIANCE, 0.0, 0.0, color.a);
}
