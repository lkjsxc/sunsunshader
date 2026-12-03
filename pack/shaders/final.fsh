#version 330 compatibility
#include "/lib/tonemap.glsl"
#include "/lib/lod/depth.glsl"
uniform sampler2D colortex0;
in vec2 uv;
out vec4 color;
void main(){ color=vec4(texture(colortex0,uv).rgb,1.0); }
