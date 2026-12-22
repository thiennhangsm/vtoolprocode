#pragma once

#include <stddef.h>

/// Caller must not free. Empty string if unavailable.
const char *vtool_platform_serial_cstr(void);