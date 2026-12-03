#version 330 compatibility
#include "/lib/lighting.glsl"
#include "/lib/atmosphere.glsl"
#include "/lib/water.glsl"
in vec2 texCoord;
in vec2 lmCoord;
in vec4 vertexColor;
uniform sampler2D gtexture;
uniform sampler2D lightmap;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 outColor;
void main() {
    vec4 albedo = texture(gtexture,texCoord) * vertexColor;
    if(albedo.a < 0.1) discard;
    outColor = vec4(albedo.rgb * texture(lightmap,lmCoord).rgb,albedo.a);
}
