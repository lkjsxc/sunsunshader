#version 330 compatibility
#include "/lib/surface.glsl"
in vec2 texCoord;
in vec2 lmCoord;
in vec4 vertexColor;
in vec3 worldNormal;
in float emission;
in vec2 grassResponse;
uniform sampler2D gtexture;
/* RENDERTARGETS: 0,1,2 */
layout(location=0) out vec4 outAlbedo;
layout(location=1) out vec4 outNormalLight;
layout(location=2) out vec4 outMaterial;
void main() {
    vec4 albedo = texture(gtexture, texCoord) * vertexColor;
    if (albedo.a < 0.1) discard;
    outAlbedo = vec4(ss_srgb_to_linear(albedo.rgb) * grassResponse.x, 1.0);
    outNormalLight = vec4(ss_encode_normal(normalize(worldNormal)), ss_vanilla_light(lmCoord));
    outMaterial = vec4(SS_CLASS_SURFACE, emission, grassResponse.y, 1.0);
}
