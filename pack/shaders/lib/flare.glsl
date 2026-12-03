#ifndef SUNSUN_FLARE_GLSL
#define SUNSUN_FLARE_GLSL

#define SS_FLARE 2 // [0 1 2 3]

float ss_flare_disc(vec2 offset, float radius) {
    return 1.0 - smoothstep(0.0, radius * radius, dot(offset, offset));
}

float ss_flare_hexagon(vec2 offset) {
    offset = abs(offset);
    return max(offset.y, dot(offset, vec2(0.8660254, 0.5)));
}

vec3 ss_lens_flare(vec2 uv, vec3 sun, float aspect, float warmth) {
    if (sun.z <= 0.0) return vec3(0.0);
    vec2 scale = vec2(aspect, 1.0);
    vec2 axis = (sun.xy - 0.5) * scale;
    vec2 p = (uv - 0.5) * scale;
    vec2 delta = p - axis;
    float radius = length(delta);
    float axisLength = length(axis);
    vec3 tint = mix(vec3(1.0, 0.87, 0.69), vec3(1.0, 0.53, 0.22), warmth);

    float halo = ss_flare_disc(delta, 0.145) * 0.13 + ss_flare_disc(delta, 0.045) * 0.18;
    float core = (1.0 - smoothstep(0.0015, 0.009, radius)) * 1.6;
    vec3 perpendicular = abs(vec3(delta.y, dot(delta, vec2(0.8660254, 0.5)),
                                 dot(delta, vec2(-0.8660254, 0.5))));
    vec3 spikes = (1.0 - smoothstep(vec3(0.0007), vec3(0.0035), perpendicular))
        * (1.0 - smoothstep(vec3(0.012), vec3(0.136, 0.087, 0.087), vec3(radius)));
    float diffraction = 0.52 * max(spikes.x, max(spikes.y, spikes.z));

    float aperture = ss_flare_hexagon(p + axis * 0.42);
    float hexEdge = smoothstep(0.044, 0.051, aperture) * (1.0 - smoothstep(0.055, 0.065, aperture));
    vec3 ghosts = tint * (0.15 * ss_flare_disc(p - axis * 0.69, 0.023)
        + 0.08 * ss_flare_disc(p - axis * 0.19, 0.035))
        + vec3(0.055, 0.25, 0.22) * (hexEdge + (1.0 - smoothstep(0.008, 0.065, aperture)) * 0.24)
        + vec3(0.13, 0.069, 0.23) * ss_flare_disc(p + axis * 1.12, 0.049)
        + vec3(0.055, 0.075, 0.17) * ss_flare_disc(p + axis * 1.55, 0.025);
    float separation = smoothstep(0.025, 0.20, axisLength);
    float veil = 0.022 * (1.0 - smoothstep(0.05, 0.38, axisLength)) * ss_flare_disc(p, 0.65);
    const float strength = float(SS_FLARE) * 0.5;
    return (sun.z * strength) * (tint * (halo + diffraction + veil)
        + mix(vec3(1.0), tint, 0.30) * core + ghosts * separation);
}

#endif
