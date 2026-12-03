#ifndef SUNSUN_EXPOSURE_GLSL
#define SUNSUN_EXPOSURE_GLSL

#define SS_EXPOSURE_LOCK 0 // [0 1]

const vec3 SS_LUMA709 = vec3(0.2126, 0.7152, 0.0722);
const float SS_EXPOSURE_BIAS = 3.0;
const float SS_MIN_EXPOSURE_GAIN = 0.25;
const float SS_MAX_EXPOSURE_GAIN = 4.0;

bool ss_has_exposure_history(float stored) {
    return stored >= SS_EXPOSURE_BIAS + log2(SS_MIN_EXPOSURE_GAIN) - 0.001
        && stored <= SS_EXPOSURE_BIAS + log2(SS_MAX_EXPOSURE_GAIN) + 0.001;
}

#endif
