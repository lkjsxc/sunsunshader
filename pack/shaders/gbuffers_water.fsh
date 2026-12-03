#version 330 compatibility
#include "/lib/surface.glsl"
#include "/lib/lighting.glsl"
#include "/lib/water.glsl"
in vec2 texCoord;
in vec2 lmCoord;
in vec4 vertexColor;
in vec3 worldNormal;
uniform sampler2D gtexture;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 outColor;
void main() {
    // Translucent geometry draws after the deferred pass: light it forward.
    vec4 albedo = texture(gtexture, texCoord) * vertexColor;
    if (albedo.a < 0.1) discard;
    vec3 light = ss_surface_light(normalize(worldNormal), ss_vanilla_light(lmCoord), 0.0);
    outColor = vec4(ss_srgb_to_linear(albedo.rgb) * light, albedo.a);
}
