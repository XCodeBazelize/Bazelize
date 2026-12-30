#define PROBE_JOIN2(a, b) a##_##b
#define PROBE_JOIN(a, b) PROBE_JOIN2(a, b)

#if __FAST_MATH__
#define PROBE_MATH fast
#else
#define PROBE_MATH safe
#endif

kernel void PROBE_JOIN(PROBE_JOIN(PROBE_JOIN(probe, PROBE_MATH), __METAL_VERSION__), PROBE_CONFIG)(
    device float *value [[buffer(0)]])
{
    *value = 1;
}
