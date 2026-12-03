#version 330 compatibility
#include "/lib/uniforms.glsl"
out vec4 lodColor;
out vec2 lodLight;
out vec3 worldNormal;
out float emission;
void main() {
    gl_Position = ftransform();
    lodColor = gl_Color;
    lodLight = (gl_TextureMatrix[1] * gl_MultiTexCoord2).xy;
    // DH reports light-emitting blocks only as coarse material classes.
    emission = (dhMaterialId == DH_BLOCK_ILLUMINATED || dhMaterialId == DH_BLOCK_LAVA) ? 1.0 : 0.0;
    worldNormal = mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal);
}
