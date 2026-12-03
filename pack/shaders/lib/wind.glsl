#ifndef SUNSUN_WIND_GLSL
#define SUNSUN_WIND_GLSL
#include "/lib/uniforms.glsl"
#include "/lib/vegetation.glsl"

// World-space displacement. Explicit time, weather and camera-relative
// position allow the same field to be evaluated for another frame.
vec3 ss_wind_offset(vec3 feet, vec3 camera, vec3 toCenter, int material,
        float seconds, float rain, float terrainFar) {
    float distance = max(abs(feet.x), abs(feet.z));
    // DH meshes have no matching plant geometry or wind attributes.
    float reach = max(16.0, min(terrainFar * 0.85, 112.0));
    float fade = 1.0 - smoothstep(reach * 0.5, reach, distance);
    if (fade <= 0.0) return vec3(0.0);

    bool leaves = material == SS_LEAVES;
    vec3 world = camera + feet;
    // Plant tops share their root's horizontal phase. Leaf positions use a
    // continuous field so adjacent blocks agree at their shared vertices.
    vec3 origin = leaves ? world : world + toCenter / 64.0;
    const float turn = 6.28318530718;
    vec3 phase = mod(origin, 128.0) * (turn / 128.0);
    float clock = seconds * (turn / 3600.0);
    float pulse = 0.5 + 0.5 * sin(dot(phase.xz, vec2(1.0, 2.0)) - 139.0 * clock);
    float gust = pulse * pulse * pulse;
    float breeze = sin(dot(phase.xz, vec2(4.0, -5.0)) - 617.0 * clock);
    float flutterHeight = leaves ? phase.y * 4.0 : 0.0;
    float flutter = sin(dot(phase.xz, vec2(9.0, 6.0)) + flutterHeight - 1103.0 * clock);
    vec2 sway = vec2(0.039 + 0.031 * breeze + 0.14 * gust,
        (0.018 + 0.032 * gust) * flutter);
    vec2 wind = mat2(0.88, 0.475, -0.475, 0.88) * sway;
    float height = ss_plant_height(toCenter.y, material);
    float bend = leaves ? 0.43 : height * height;
    return vec3(wind.x, 0.0, wind.y) * (bend * fade * (1.0 + 0.55 * rain));
}

// Add a delta to the loader's regular clip-space position in both passes.
vec4 ss_wind_clip_offset(vec4 position, mat4 inverseView, vec3 toCenter, int material) {
    vec3 feet = (inverseView * (gl_ModelViewMatrix * position)).xyz;
    vec3 offset = ss_wind_offset(feet, cameraPosition, toCenter, material, frameTimeCounter, rainStrength, far);
    return gl_ProjectionMatrix * vec4(mat3(gl_ModelViewMatrix) * offset, 0.0);
}
#endif
