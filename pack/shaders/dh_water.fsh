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
    vec3 color = ss_shade(ss_srgb_to_linear(lodColor.rgb), normalize(worldNormal), ss_vanilla_light(lodLight), 0.0, vec3(1.0));
    outColor = vec4(color, lodColor.a);
}
