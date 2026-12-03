#version 330 compatibility
#include "/lib/uniforms.glsl"
out vec4 lodColor;
out vec2 lodLight;
out vec3 worldNormal;
void main() {
    gl_Position = ftransform();
    lodColor = gl_Color;
    lodLight = (gl_TextureMatrix[1] * gl_MultiTexCoord2).xy;
    worldNormal = mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal);
}
