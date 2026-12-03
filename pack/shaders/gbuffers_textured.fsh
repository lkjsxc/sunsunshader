#version 330 compatibility
#include "/lib/surface.glsl"
#include "/lib/lighting.glsl"
in vec2 texCoord;
in vec2 lmCoord;
in vec4 vertexColor;
in vec3 worldNormal;
in vec3 feetPosition;
uniform sampler2D gtexture;
/* RENDERTARGETS: 0,2 */
layout(location=0) out vec4 outColor;
layout(location=1) out vec4 outMaterial;
void main() {
    // Lit forward with the shared surface light, so it may draw before or
    // after the deferred pass; the class marks it as finished radiance.
    vec4 albedo = texture(gtexture, texCoord) * vertexColor;
    if (albedo.a < 0.1) discard;
    vec3 normal = normalize(worldNormal);
    vec3 light = ss_surface_light(normal, ss_vanilla_light(lmCoord), 0.0, ss_shadow_visibility(feetPosition, normal, gl_FragCoord.xy));
    outColor = vec4(ss_srgb_to_linear(albedo.rgb) * light, albedo.a);
    outMaterial = vec4(SS_CLASS_RADIANCE, 0.0, 0.0, albedo.a);
}
