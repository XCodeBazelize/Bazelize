// The target states GCC_PREPROCESSOR_DEFINITIONS without $(inherited), so its
// value replaces the project's.
#if defined(PROJECT_XCCONFIG) || defined(PROJECT) || !defined(TARGET_ONLY)
#error the target's definitions must replace the project's
#endif

int main(void) {
    return 0;
}
