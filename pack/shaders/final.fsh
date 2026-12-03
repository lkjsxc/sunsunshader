#version 330 compatibility
#include "/lib/surface.glsl"
#include "/lib/tonemap.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/flare.glsl"
uniform sampler2D colortex0;
in vec2 uv;
flat in float exposureGain;
flat in vec3 flareSun;
flat in float flareWarmth;
out vec4 color;

// Gentle bloom on HDR radiance: bright sky, sun, clouds and torches spill a
// soft halo. Three rings of 8 taps at growing radii on the scene colour, with
// a knee so ordinary lit surfaces do not glow; the halo is added in linear
// light before the one display transform.
vec3 ss_bloom_tap(vec2 coordinate) {
    vec3 c = texture(colortex0, clamp(coordinate, vec2(0.001), vec2(0.999))).rgb;
    float peak = max(c.r, max(c.g, c.b));
    return c * smoothstep(0.85, 2.4, peak);
}

void main() {
    vec3 scene = texture(colortex0, uv).rgb;
    vec2 pixel = vec2(1.0 / viewWidth, 1.0 / viewHeight);
    float scale = viewHeight / 1080.0;
    vec3 halo = vec3(0.0);
    float total = 0.0;
    for (int ring = 0; ring < 2; ring++) {
        float radius = (6.0 + float(ring) * 15.0) * scale;
        float weight = 1.0 / (1.0 + float(ring) * 1.4);
        for (int i = 0; i < 8; i++) {
            float angle = (float(i) + 0.5 * float(ring)) * 0.785398;
            halo += ss_bloom_tap(uv + vec2(cos(angle), sin(angle)) * radius * pixel) * weight;
            total += weight;
        }
    }
    scene += halo / total * 0.42;
#if SS_FLARE > 0
    scene += ss_lens_flare(uv, flareSun, viewWidth / viewHeight, flareWarmth);
#endif
    color = vec4(ss_linear_to_srgb(ss_display(scene, exposureGain)), 1.0);
}
