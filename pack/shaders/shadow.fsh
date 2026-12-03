#version 330 compatibility
in vec2 texCoord;
in vec4 vertexColor;
uniform sampler2D gtexture;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 outTint;
void main() {
    vec4 albedo = texture(gtexture, texCoord) * vertexColor;
    if (albedo.a < 0.1) discard;
    // Tint of this caster and its coverage; opaque casters read as coverage 1.
    outTint = vec4(albedo.rgb, albedo.a);
}
