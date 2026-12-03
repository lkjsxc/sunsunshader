#version 330 compatibility
#include "/lib/uniforms.glsl"
out vec2 texCoord;
out vec2 lmCoord;
out vec4 vertexColor;
out vec3 worldNormal;
out float emission;
#ifdef IRIS_FEATURE_BLOCK_EMISSION_ATTRIBUTE
in vec4 at_midBlock;
#endif
void main() {
    gl_Position = ftransform();
    texCoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmCoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    vertexColor = gl_Color;
#ifdef IRIS_FEATURE_BLOCK_EMISSION_ATTRIBUTE
    emission = clamp(at_midBlock.w / 15.0, 0.0, 1.0);
#else
    emission = 0.0;
#endif
    worldNormal = mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal);
}
