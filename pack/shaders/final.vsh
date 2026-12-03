#version 330 compatibility
#include "/lib/exposure.glsl"
uniform sampler2D colortex3;
out vec2 uv;
flat out float exposureGain;

void main() {
    gl_Position = ftransform();
    uv = gl_MultiTexCoord0.xy;
    float stored = texelFetch(colortex3, ivec2(0), 0).r;
    exposureGain = ss_has_exposure_history(stored) ? exp2(stored - SS_EXPOSURE_BIAS) : 1.0;
}
