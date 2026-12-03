#version 330 compatibility
#include "/lib/wind.glsl"
out vec2 texCoord;
out vec2 lmCoord;
out vec4 vertexColor;
out vec3 worldNormal;
out float emission;
out vec2 grassResponse;
in vec4 mc_Entity;
in vec4 at_midBlock;
void main() {
    gl_Position = ftransform();
    texCoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmCoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    vertexColor = gl_Color;
#ifdef IRIS_FEATURE_BLOCK_EMISSION_ATTRIBUTE
    emission = clamp(at_midBlock.w / 15.0, 0.0, 1.0);
#else
    emission = 0.0;
#endif
    // Crossed grass quads are a cutout representation of a tuft. Use the
    // model's upward shade direction for irradiance and contact shading, so
    // the two sides of a blade receive the same light.
    int material = int(floor(mc_Entity.x + 0.5));
    if (ss_is_wind_vegetation(material)) {
        gl_Position += ss_wind_clip_offset(gl_Vertex, gbufferModelViewInverse, at_midBlock.xyz, material);
    }
    worldNormal = mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal);
    grassResponse = vec2(1.0, 0.0);
    if (ss_is_grass(material)) {
        float height = ss_plant_height(at_midBlock.y, material);
        float facing = abs(dot(worldNormal, ss_sun_direction()));
        grassResponse = vec2(mix(0.82, 1.05, smoothstep(0.0, 1.0, height)), facing * height);
        worldNormal = vec3(0.0, 1.0, 0.0);
    }
}
