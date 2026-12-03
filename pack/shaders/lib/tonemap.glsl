#ifndef SUNSUN_TONEMAP_GLSL
#define SUNSUN_TONEMAP_GLSL
#include "/lib/uniforms.glsl"
#include "/lib/exposure.glsl"
// The single display transform, applied once in final (from 4aced69
// tonemap.wgsl): luminance-preserving toe and exponential photographic
// shoulder. Colour is retained in shade; only bright highlights desaturate.
// Exposure 1.2 and sun 1.45 (lighting.glsl) were measured on the village noon
// scene against 4aced69 noon.jpg: lit-grass luminance within ~5 % of the
// reference and shaded ground at 58 against 60 (12-03).
const float SS_EXPOSURE = 1.2;

vec3 ss_display(vec3 inColor, float exposureGain) {
    // The player brightness control lifts only faint, already lit detail.
    // Multiplication keeps a zero-radiance room exactly black.
    float inputLuma = dot(max(inColor, vec3(0.0)), SS_LUMA709);
    float playerGain = 1.0 + 0.25 * screenBrightness * (1.0 - smoothstep(0.002, 0.06, inputLuma));
    vec3 scene = max(inColor * (SS_EXPOSURE * exposureGain) * playerGain, vec3(0.0));
    float luma = dot(scene, SS_LUMA709);
    float toe = luma * (luma + 0.045) / (luma + 0.060);
    float mapped = 1.0 - exp(-toe * 1.55);
    vec3 color = scene * (mapped / max(luma, 0.00001));
    // A small neutral shoulder allows hot cores without whitening whole lava;
    // the brightest channel then rolls smoothly inside the display gamut.
    color = mix(color, vec3(mapped), smoothstep(0.65, 3.5, luma) * 0.08);
    float peak = max(color.r, max(color.g, color.b));
    float over = max(peak - 0.78, 0.0);
    float peakMapped = min(peak, 0.78) + 0.22 * (1.0 - exp(-over / 0.22));
    color *= peakMapped / max(peak, 0.00001);
    return clamp(color, 0.0, 1.0);
}
#endif
