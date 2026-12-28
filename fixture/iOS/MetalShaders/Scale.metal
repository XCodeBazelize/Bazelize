#include <metal_stdlib>
#include "ShaderTypes.h"

using namespace metal;

kernel void scale(device float *values [[buffer(0)]], uint index [[thread_position_in_grid]]) {
    values[index] *= kScaleFactor;
}
