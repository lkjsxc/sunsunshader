#version 330 compatibility
// Vanilla sky gradient and stars, kept as radiance.
out vec4 vertexColor;
void main() {
    gl_Position = ftransform();
    vertexColor = gl_Color;
}
