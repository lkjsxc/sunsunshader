#ifndef SUNSUN_FLARE_GLSL
#define SUNSUN_FLARE_GLSL

float ss_flare_disc(vec2 offset, float radius) {
    return 1.0 - smoothstep(0.0, radius * radius, dot(offset, offset));
}

vec3 ss_lens_flare(vec2 uv, vec3 sun, float aspect) {
    if (sun.z <= 0.0) return vec3(0.0);
    vec2 scale = vec2(aspect, 1.0);
    vec2 axis = (sun.xy - 0.5) * scale;
    vec2 p = (uv - 0.5) * scale;
    vec2 delta = p - axis;

    float halo = ss_flare_disc(delta, 0.16) * 0.11 + ss_flare_disc(delta, 0.043) * 0.18;
    float spread = 1.0 - smoothstep(0.0, 0.34, abs(delta.x));
    float core = 1.0 - smoothstep(0.0, 0.006, abs(delta.y));
    float skirt = 1.0 - smoothstep(0.0, 0.016, abs(delta.y));
    float streak = spread * spread * (core * 0.085 + skirt * 0.028);

    vec2 ghost = p + axis * 0.60;
    float ring = ss_flare_disc(ghost, 0.065) - ss_flare_disc(ghost, 0.044);
    vec3 ghosts = vec3(0.065, 0.16, 0.13) * ring
        + vec3(0.11, 0.065, 0.043) * ss_flare_disc(p + axis * 1.27, 0.030)
        + vec3(0.055, 0.075, 0.10) * ss_flare_disc(p - axis * 0.24, 0.021);
    float separation = smoothstep(0.04, 0.22, length(axis));
    return sun.z * (vec3(1.0, 0.78, 0.51) * halo
        + vec3(1.0, 0.85, 0.66) * streak + ghosts * separation);
}

#endif
