#version 330 compatibility
#include "/lib/lighting.glsl"
#include "/lib/atmosphere.glsl"
#include "/lib/water.glsl"
in vec4 lodColor;
in vec2 lodLight;
in vec3 viewPosition;
uniform sampler2D lightmap;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 outColor;
void main() {
    // DH supplies averaged vertex color; do not apply a diagnostic tint.
    outColor = lodColor;
}
