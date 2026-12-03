#version 330 compatibility
#include "/lib/surface.glsl"
#include "/lib/lighting.glsl"
#include "/lib/water.glsl"
in vec2 texCoord;
in vec2 lmCoord;
in vec4 vertexColor;
in vec3 worldNormal;
in vec3 feetPosition;
uniform sampler2D gtexture;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 outColor;
void main() {
    // Translucent geometry draws after the deferred pass: light it forward.
    vec4 albedo = texture(gtexture, texCoord) * vertexColor;
    if (albedo.a < 0.1) discard;
    vec3 normal = normalize(worldNormal);
    vec3 shadow = ss_shadow_visibility(feetPosition, normal, gl_FragCoord.xy);
    vec3 color = ss_shade(ss_srgb_to_linear(albedo.rgb), normal, ss_vanilla_light(lmCoord), 0.0, shadow);
    outColor = vec4(color, albedo.a);
}
