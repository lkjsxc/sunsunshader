#version 330 compatibility
#include "/lib/surface.glsl"
#include "/lib/lighting.glsl"
#include "/lib/water.glsl"
in vec4 lodColor;
in vec2 lodLight;
in vec3 worldNormal;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 outColor;
void main() {
    vec3 light = ss_surface_light(normalize(worldNormal), ss_vanilla_light(lodLight), 0.0);
    outColor = vec4(ss_srgb_to_linear(lodColor.rgb) * light, lodColor.a);
}
