#ifndef SUNSUN_TONEMAP_GLSL
#define SUNSUN_TONEMAP_GLSL
// The single display transform, applied once in final to linear scene light.
// Neutral stage: clip to the display range.
vec3 ss_display(vec3 color) {
    return clamp(color, 0.0, 1.0);
}
#endif
