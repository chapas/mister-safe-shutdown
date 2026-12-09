#pragma once

#include <stdbool.h>

// Called only after the native OSD Yes selection. Never invokes a dialog script.
bool zaparoo_shutdown_confirmed(void);
