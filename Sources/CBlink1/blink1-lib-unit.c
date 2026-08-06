// Compiles the vendored blink1 library as part of the CBlink1 target.
// The real source lives in the third_party/blink1-tool submodule; SwiftPM only
// compiles .c files under this target's directory, so we include it here.
#ifndef USE_HIDAPI
#define USE_HIDAPI 1
#endif

#include "../../third_party/blink1-tool/blink1-lib.c"
