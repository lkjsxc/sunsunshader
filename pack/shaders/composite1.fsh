#version 330 compatibility
uniform sampler2D colortex0;
uniform sampler2D colortex3;
uniform float frameTime;
#include "/lib/exposure.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/flare.glsl"
#if SS_FLARE > 0
#include "/lib/sun_visibility.glsl"
#endif

/*
const int colortex3Format = RGBA32F;
*/
const bool colortex3Clear = false;
/* RENDERTARGETS: 3 */
layout(location=0) out vec4 optics;

void main() {
#if SS_EXPOSURE_LOCK == 1
    // Use the calibrated display exposure for matched lighting captures.
    float exposureHistory = SS_EXPOSURE_BIAS;
#else
    // Meter once per frame, after water and fog, before bloom and flare. The
    // fixed grid and bounded log average keep small highlights from driving it.
    float meter = 0.0;
    float totalWeight = 0.0;
    const ivec2 grid = ivec2(9, 7);
    for (int y = 0; y < grid.y; y++) {
        for (int x = 0; x < grid.x; x++) {
            vec2 uv = (vec2(x, y) + 0.5) / vec2(grid);
            vec2 offset = uv - 0.5;
            float weight = 1.0 - 1.4 * dot(offset, offset);
            float luma = dot(max(texture(colortex0, uv).rgb, vec3(0.0)), SS_LUMA709);
            meter += weight * log2(clamp(luma, 0.012, 1.2));
            totalWeight += weight;
        }
    }

    // Preserve the calibrated moonlit look. In daylight, a dark interior can
    // open up further, and a bright exterior retains highlight detail.
    float day = smoothstep(-0.07, 0.16, ss_sun_direction().y);
    float maxGain = mix(1.0, SS_MAX_EXPOSURE_GAIN, day);
    float target = clamp((log2(0.22) - meter / totalWeight) * 1.10,
                         log2(SS_MIN_EXPOSURE_GAIN), log2(maxGain));

    // A zeroed target marks a new or resized history. Store a positive bias
    // so zero cannot represent a valid exposure, including at neutral gain.
    float previous = texelFetch(colortex3, ivec2(0), 0).r;
    float adapted = target;
    if (ss_has_exposure_history(previous)) {
        float start = previous - SS_EXPOSURE_BIAS;
        float change = target - start;
        float timeConstant = change < 0.0 ? 0.40 : 1.32;
        float blend = 1.0 - exp(-clamp(frameTime, 0.0, 0.25) / timeConstant);
        // A small dead band rejects single-sample changes around equilibrium.
        adapted = start + sign(change) * max(abs(change) - 0.016, 0.0) * blend;
    }
    float exposureHistory = min(adapted, log2(maxGain)) + SS_EXPOSURE_BIAS;
#endif
#if SS_FLARE > 0
    optics = vec4(exposureHistory, ss_sun_flare_sample());
#else
    optics = vec4(exposureHistory, vec3(0.0));
#endif
}
