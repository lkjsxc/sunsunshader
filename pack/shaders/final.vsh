#version 330 compatibility
#include "/lib/exposure.glsl"
uniform sampler2D colortex3;
out vec2 uv;
flat out float exposureGain;
flat out vec3 flareSun;

void main() {
    gl_Position = ftransform();
    uv = gl_MultiTexCoord0.xy;
    vec4 optics = texelFetch(colortex3, ivec2(0), 0);
    exposureGain = ss_has_exposure_history(optics.r) ? exp2(optics.r - SS_EXPOSURE_BIAS) : 1.0;
    flareSun = optics.gba;
}
