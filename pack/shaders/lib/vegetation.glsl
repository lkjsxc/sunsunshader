#ifndef SUNSUN_VEGETATION_GLSL
#define SUNSUN_VEGETATION_GLSL
// Material IDs supplied by block.properties, rounded to the nearest integer
// because adapters may supply mc_Entity as a floating-point attribute.
const int SS_SHORT_GRASS = 10002;
const int SS_TALL_GRASS_LOWER = 10003;
const int SS_TALL_GRASS_UPPER = 10004;

bool ss_is_grass(int material) {
    return material >= SS_SHORT_GRASS && material <= SS_TALL_GRASS_UPPER;
}

// at_midBlock points from the vertex to the block centre in 1/64-block units.
float ss_plant_height(float toCenterY, bool doubleHeight, bool upperHalf) {
    float height = clamp(0.5 - toCenterY / 64.0, 0.0, 1.0);
    return doubleHeight ? 0.5 * (height + float(upperHalf)) : height;
}
#endif
