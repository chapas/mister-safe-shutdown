#include "shutdown.h"

#include <unistd.h>
#include <cerrno>
#include <climits>
#include <cstdlib>
#include <cstring>

// The script's --confirmed mode must bypass its dialog and perform the
// normal service shutdown and poweroff sequence. This function is called
// only after the native OSD Yes selection.
bool zaparoo_shutdown_confirmed(void)
{
	const char *marker = "/tmp/mister-shutdown-synced";
	char resolved[PATH_MAX];
	if (realpath(marker, resolved) && strcmp(marker, resolved)) return false;
	if (unlink(marker) && errno != ENOENT) return false;
	pid_t pid = fork();
	if (pid < 0) return false;
	if (!pid)
	{
		execl("/media/fat/Scripts/4_Shutdown.sh", "4_Shutdown.sh", "--confirmed", (char *)NULL);
		_exit(127);
	}
	return true;
}
