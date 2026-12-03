#version 330 compatibility
#include "/lib/uniforms.glsl"
// Fallback for entities, block entities, hand, particles and weather.
out vec2 texCoord;
out vec2 lmCoord;
out vec4 vertexColor;
out vec3 worldNormal;
out vec3 feetPosition;
void main() {
    gl_Position = ftransform();
    texCoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmCoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    vertexColor = gl_Color;
    feetPosition = (gbufferModelViewInverse * (gl_ModelViewMatrix * gl_Vertex)).xyz;
    worldNormal = mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal);
}
