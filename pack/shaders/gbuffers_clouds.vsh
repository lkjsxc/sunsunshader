#version 330 compatibility
// Vanilla clouds.
out vec2 texCoord;
out vec4 vertexColor;
void main() {
    gl_Position = ftransform();
    texCoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vertexColor = gl_Color;
}
