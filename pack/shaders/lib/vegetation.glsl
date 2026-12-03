#ifndef SUNSUN_VEGETATION_GLSL
#define SUNSUN_VEGETATION_GLSL
// Material IDs supplied by block.properties, rounded to the nearest integer
// because adapters may supply mc_Entity as a floating-point attribute.
const int SS_SHORT_GRASS = 10002;
const int SS_TALL_GRASS_LOWER = 10003;
const int SS_TALL_GRASS_UPPER = 10004;
const int SS_SHORT_PLANT = 10005;
const int SS_TALL_PLANT_LOWER = 10006;
const int SS_TALL_PLANT_UPPER = 10007;
const int SS_LEAVES = 10008;

bool ss_is_grass(int material) {
    return material >= SS_SHORT_GRASS && material <= SS_TALL_GRASS_UPPER;
}

bool ss_is_wind_vegetation(int material) {
    return material >= SS_SHORT_GRASS && material <= SS_LEAVES;
}

// at_midBlock points from the vertex to the block centre in 1/64-block units.
float ss_plant_height(float toCenterY, int material) {
    float height = clamp(0.5 - toCenterY / 64.0, 0.0, 1.0);
    bool upperHalf = material == SS_TALL_GRASS_UPPER || material == SS_TALL_PLANT_UPPER;
    bool doubleHeight = upperHalf || material == SS_TALL_GRASS_LOWER || material == SS_TALL_PLANT_LOWER;
    return doubleHeight ? 0.5 * (height + float(upperHalf)) : height;
}
#endif
