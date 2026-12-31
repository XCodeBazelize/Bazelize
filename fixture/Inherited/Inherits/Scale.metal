// scale_factor.h is only on the project's MTL_HEADER_SEARCH_PATHS, which the
// target reaches through $(inherited).
#include <metal_stdlib>
#include "scale_factor.h"
using namespace metal;

kernel void scale(device float *values [[buffer(0)]], uint index [[thread_position_in_grid]]) {
    values[index] *= SCALE_FACTOR;
}
