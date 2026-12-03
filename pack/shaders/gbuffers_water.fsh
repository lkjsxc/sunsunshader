#version 330 compatibility
#include "/lib/surface.glsl"
#include "/lib/lighting.glsl"
in vec2 texCoord;
in vec2 lmCoord;
in vec4 vertexColor;
in vec3 worldNormal;
in vec3 feetPosition;
in float isWater;
uniform sampler2D gtexture;
/* RENDERTARGETS: 0,1,2 */
layout(location=0) out vec4 outColor;
layout(location=1) out vec4 outNormalLight;
layout(location=2) out vec4 outMaterial;
void main() {
    vec4 albedo = texture(gtexture, texCoord) * vertexColor;
    if (albedo.a < 0.1) discard;
    vec3 normal = normalize(worldNormal);
    vec2 light = ss_vanilla_light(lmCoord);
    outNormalLight = vec4(ss_encode_normal(normal), light);
    // Water seen from above is shaded in composite (lib/water.glsl) from the
    // scene beneath; it adds no colour here. Seen from inside it, and every
    // other translucent block, is lit forward and blended.
    if (isWater > 0.5 && isEyeInWater == 0) {
        outColor = vec4(0.0);
        outMaterial = vec4(SS_CLASS_WATER, 0.0, 0.0, 1.0);
        return;
    }
    vec3 shadow = ss_shadow_visibility(feetPosition, normal, gl_FragCoord.xy);
    outColor = vec4(ss_shade(ss_srgb_to_linear(albedo.rgb), normal, light, 0.0, shadow, 0.0), albedo.a);
    outMaterial = vec4(SS_CLASS_RADIANCE, 0.0, 0.0, 1.0);
}
