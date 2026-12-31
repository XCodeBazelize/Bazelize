#include "MetalShared.h"

#define PROBE_JOIN2(a, b) a##_##b
#define PROBE_JOIN(a, b) PROBE_JOIN2(a, b)

#if __FAST_MATH__
#define PROBE_MATH fast
#else
#define PROBE_MATH safe
#endif

// metal-settings-probe-source: recorded in the library only with debug info that includes sources.
kernel void PROBE_JOIN(PROBE_JOIN(PROBE_JOIN(PROBE_JOIN(probe, PROBE_MATH), __METAL_VERSION__), SHARED_TAG), PROBE_CONFIG)(
    device float *value [[buffer(0)]])
{
    *value = 1;
}
