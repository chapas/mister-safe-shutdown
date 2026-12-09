#!/bin/bash
# Gracefully shut down the MiSTer.
# Accessible from the MiSTer OSD: Scripts -> 4_Shutdown
#
# Why this exists: pulling the power plug while the SD card is mounted can
# leave the FAT partition dirty and corrupt files. This script flushes all writes, stops the services that keep
# state on disk, then powers off cleanly.

TARGET_DIR="/media/fat"
[ -d "$TARGET_DIR" ] || { echo 'MiSTer FAT root is unavailable' >&2; exit 1; }

MSG="Do you really want to shutdown?

This will stop Zaparoo, sync the SD card and halt MiSTer.
The DE10-Nano cannot cut its own power. Wait for the
'SAFE TO POWER OFF' message before unplugging it."

# --- Confirm with the user ---------------------------------------------
# MiSTer's OSD supplies the script's terminal streams. Leave them alone:
# redirecting dialog to /dev/tty or /dev/console can hide it from the OSD.
DIALOG=""
if command -v dialog >/dev/null 2>&1; then
    DIALOG="dialog"
elif [ -x /media/fat/linux/dialog/dialog ]; then
    DIALOG="/media/fat/linux/dialog/dialog"
fi

CONFIRMED=0
if [ "${1:-}" = "--confirmed" ]; then
    # Used only after a Yes selection in MiSTer's native OSD confirmation.
    CONFIRMED=1
elif [ -n "$DIALOG" ]; then
    # Any dialog error, Escape, timeout or No cancels.
    "$DIALOG" --keep-window --defaultno --timeout 20 --title "MiSTer Shutdown" \
        --yesno "$MSG" 11 66 && CONFIRMED=1
else
    clear
    echo "$MSG"
    echo ""
    read -r -t 30 -p "Shut down now? [y/N] " ANSWER
    case "$ANSWER" in
        [yY]|[yY][eE][sS]) CONFIRMED=1 ;;
    esac
fi

if [ "$CONFIRMED" -ne 1 ]; then
    exit 0
fi

# --- Perform the shutdown ----------------------------------------------
# This marker is on the volatile filesystem, never the SD card. A previous
# shutdown attempt must not be mistaken for the current one.
SAFE_MARKER=/tmp/mister-shutdown-synced
[ "$(readlink -f "$SAFE_MARKER")" = "$SAFE_MARKER" ] || exit 1
rm -f "$SAFE_MARKER"
(
    # Stop Zaparoo so its SQLite DB is closed cleanly.
    if [ -x "$TARGET_DIR/Scripts/zaparoo.sh" ]; then
        "$TARGET_DIR/Scripts/zaparoo.sh" -service stop >/dev/null 2>&1
    fi

    # Give the sync a moment, then flush twice (belt and braces).
    sleep 1
    sync || exit 1
    sleep 1
    sync || exit 1
    # Allow seven more seconds for shutdown activity to settle. The native
    # menu keeps showing 'Please wait' during this interval.
    sleep 7
    # Signal the native OSD only after both sync operations and this wait.
    # /tmp is volatile, so publishing this marker performs no SD-card write.
    : > "$SAFE_MARKER" || exit 1

    # The DE10-Nano cannot cut its own power. Leave the final status on
    # screen even if the framebuffer freezes after Linux halts.
    {
        echo ""
        echo "=============================================================="
        echo "   ALL DATA SYNCED - SAFE TO POWER OFF NOW"
        echo "=============================================================="
        echo ""
        echo "   The MiSTer cannot switch off its own power."
        echo "   You may now safely unplug the power cable."
        echo ""
    } > /dev/console 2>/dev/null || true

    # Let the native OSD render the marker before poweroff stops Main.
    sleep 1

    # Power off. `poweroff` is the correct verb on MiSTer; it flushes
    # and halts the CPU. It cannot cut power on this board.
    /sbin/poweroff
) >/dev/null 2>&1 &

exit 0
