#ifndef SUNSUN_SURFACE_GLSL
#define SUNSUN_SURFACE_GLSL
// Adapter-neutral surface contract shared by vanilla and DH geometry.
//   colortex0  rgb linear albedo for deferred surfaces, otherwise linear
//              radiance (sky, forward-lit fallbacks); a coverage.
//   colortex1  xy octahedral world normal, z block light, w sky light (0..1).
//   colortex2  x surface class, y emission (0..1).
// The deferred pass lights only SS_CLASS_SURFACE and SS_CLASS_LOD; every other
// class already holds radiance and passes through unchanged. On sky pixels the
// deferred sky replaces colortex0 unless the class is SS_CLASS_SKY_RADIANCE.
const float SS_CLASS_RADIANCE = 0.0;
const float SS_CLASS_SURFACE = 1.0;
const float SS_CLASS_LOD = 2.0;
// Radiance drawn over the sky without depth (DH clouds draw before deferred):
// the deferred sky keeps these pixels.
const float SS_CLASS_SKY_RADIANCE = 3.0;
// Water surface: the composite pass shades it from the opaque scene beneath.
// colortex0 carries zero coverage there; colortex1 the up normal and light.
const float SS_CLASS_WATER = 4.0;

vec3 ss_srgb_to_linear(vec3 c) {
    c = clamp(c, 0.0, 1.0);
    return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

vec3 ss_linear_to_srgb(vec3 c) {
    c = clamp(c, 0.0, 1.0);
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

// Hue-preserving world range: the look was tuned with surface radiance
// bounded to one before the display shoulder.
vec3 ss_world_bound(vec3 color) {
    vec3 positive = max(color, vec3(0.0));
    return positive / max(max(positive.r, max(positive.g, positive.b)), 1.0);
}

vec2 ss_oct_wrap(vec2 v) {
    return (1.0 - abs(v.yx)) * vec2(v.x >= 0.0 ? 1.0 : -1.0, v.y >= 0.0 ? 1.0 : -1.0);
}

vec2 ss_encode_normal(vec3 n) {
    n /= abs(n.x) + abs(n.y) + abs(n.z);
    return n.z >= 0.0 ? n.xy : ss_oct_wrap(n.xy);
}

vec3 ss_decode_normal(vec2 e) {
    vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
    if (n.z < 0.0) n.xy = ss_oct_wrap(n.xy);
    return normalize(n);
}

// Vanilla lightmap coordinates span texel centres 0.5/16 .. 15.5/16.
vec2 ss_vanilla_light(vec2 lm) {
    return clamp((lm - 1.0 / 32.0) * (16.0 / 15.0), 0.0, 1.0);
}
#endif
