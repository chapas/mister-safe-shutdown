#!/bin/sh
set -eu
DEST=${MISTER_FAT_ROOT:-/media/fat}
case "$DEST" in /*) ;; *) exit 1;; esac
[ -d "$DEST" ] && [ ! -L "$DEST" ] && [ -d "$DEST/zaparoo" ] && [ ! -L "$DEST/zaparoo" ] || exit 1
DEST=$(cd "$DEST" && pwd -P)
MAIN="$DEST/zaparoo/MiSTer_Zaparoo"
[ -f "$MAIN" ] && [ ! -L "$MAIN" ] || exit 1
[ "$(sha256sum "$MAIN" | awk '{print $1}')" = d9dc7a2e508debc714c05f616acfc27c19e0aedcbc8e07d9835f79dee793f8c7 ] || { echo 'Current custom Main changed; refusing overwrite' >&2; exit 1; }
[ "$#" -eq 1 ] || { echo 'Usage: uninstall.sh /media/fat/zaparoo/MiSTer_Zaparoo.pre-shutdown.TIMESTAMP.PID.bak' >&2; exit 1; }
BACKUP=$1
case "$BACKUP" in "$DEST"/zaparoo/MiSTer_Zaparoo.pre-shutdown.*.bak) ;; *) echo 'Backup must be in custom Main directory' >&2; exit 1;; esac
[ -f "$BACKUP" ] && [ ! -L "$BACKUP" ] && [ "$(readlink -f "$BACKUP")" = "$BACKUP" ] || exit 1
TMP=$(mktemp "$DEST/zaparoo/.MiSTer_Zaparoo.restore.XXXXXXXX")
cleanup() { [ "$(readlink -f "$TMP")" = "$DEST/zaparoo/$(basename "$TMP")" ] && rm -f -- "$TMP"; }
trap cleanup EXIT HUP INT TERM
cp -p "$BACKUP" "$TMP"
[ "$(sha256sum "$TMP" | awk '{print $1}')" = "$(sha256sum "$BACKUP" | awk '{print $1}')" ] || exit 1
[ "$(readlink -f "$MAIN")" = "$DEST/zaparoo/MiSTer_Zaparoo" ] || exit 1
mv -f -- "$TMP" "$MAIN"
trap - EXIT HUP INT TERM
sync
printf 'Restored custom Main from %s. Restart MiSTer normally. Shutdown script remains installed; manually remove only if unused.\n' "$BACKUP"
