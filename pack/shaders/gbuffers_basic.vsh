#version 330 compatibility
// Untextured fallback: outlines, leash and other plain geometry.
out vec4 vertexColor;
void main() {
    gl_Position = ftransform();
    vertexColor = gl_Color;
}
