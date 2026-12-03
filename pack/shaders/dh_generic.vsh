#version 330 compatibility
// DH generic objects (its clouds and beacon beams): untextured vertex colour.
out vec4 vertexColor;
void main() {
    gl_Position = ftransform();
    vertexColor = gl_Color;
}
