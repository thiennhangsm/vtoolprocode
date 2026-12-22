#pragma once

#include <stdbool.h>

/// Full device reboot (FrontBoard / GraphicsServices / launchctl / kernel). Returns true if a path was invoked.
bool VToolRebootDevice(void);
bool VToolRebootNotifyHints(void);
/// Runtime anti-debug / anti-hook check (exits cleanly if debugger or hook framework is attached).
void VToolSecurityGuardCheck(void);