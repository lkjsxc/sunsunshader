#version 330 compatibility
#include "/lib/uniforms.glsl"
out vec2 texCoord;
out vec2 lmCoord;
out vec4 vertexColor;
out vec3 worldNormal;
out float emission;
in vec4 mc_Entity;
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
    // Crossed grass quads are a cutout representation of a tuft. Use the
    // model's upward shade direction for irradiance and contact shading, so
    // the two sides of a blade receive the same light.
    bool grass = abs(mc_Entity.x - 10002.0) < 0.5;
    worldNormal = grass ? vec3(0.0, 1.0, 0.0)
                        : mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal);
}
