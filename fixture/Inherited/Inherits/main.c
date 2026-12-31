// Compiles only when every level of GCC_PREPROCESSOR_DEFINITIONS reached it and
// both HEADER_SEARCH_PATHS directories, each with a space in its name, are
// searched: the target's $(inherited) keeps what the levels below it set.
#include <stdio.h>
#include "project_header.h"
#include "target_header.h"

#if !defined(PROJECT_XCCONFIG) || !defined(PROJECT) || !defined(TARGET_XCCONFIG) || !defined(TARGET)
#error a level of GCC_PREPROCESSOR_DEFINITIONS is missing
#endif

int main(void) {
    printf("%s\n", QUOTED);
    return 0;
}
