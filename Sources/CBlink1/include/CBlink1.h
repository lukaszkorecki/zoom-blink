#pragma once

// The blink1 public API, from the vendored third_party/blink1-tool submodule.
// USE_HIDAPI selects the HIDAPI backend (the only one we build on macOS).
#ifndef USE_HIDAPI
#define USE_HIDAPI 1
#endif

// Relative to this file (Sources/CBlink1/include/) so the module builds without
// relying on the importer picking up the target's header search paths.
#include "../../../third_party/blink1-tool/blink1-lib.h"
