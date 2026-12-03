#version 330 compatibility
#include "/lib/surface.glsl"
#include "/lib/tonemap.glsl"
uniform sampler2D colortex0;
in vec2 uv;
out vec4 color;
void main() {
    color = vec4(ss_linear_to_srgb(ss_display(texture(colortex0, uv).rgb)), 1.0);
}
