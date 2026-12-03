#version 330 compatibility
#include "/lib/wind.glsl"
uniform mat4 shadowModelViewInverse;
in vec4 mc_Entity;
in vec4 at_midBlock;
out vec2 texCoord;
out vec4 vertexColor;
void main() {
    gl_Position = ftransform();
    int material = int(floor(mc_Entity.x + 0.5));
    if (ss_is_wind_vegetation(material)) {
        gl_Position += ss_wind_clip_offset(gl_Vertex, shadowModelViewInverse, at_midBlock.xyz, material);
    }
    texCoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vertexColor = gl_Color;
}
