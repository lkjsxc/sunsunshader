#version 330 compatibility
out vec4 lodColor;
out vec2 lodLight;
out vec3 viewPosition;
void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    gl_Position = gl_ProjectionMatrix * view;
    viewPosition = view.xyz;
    lodColor = gl_Color;
    lodLight = gl_MultiTexCoord2.xy;
}
