#!/bin/sh
# Explicit opt-in installation only; never runs shutdown.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
DEST=${MISTER_FAT_ROOT:-/media/fat}
case "$DEST" in /*) ;; *) echo 'FAT root must be absolute' >&2; exit 1;; esac
[ -d "$DEST" ] && [ ! -L "$DEST" ] && [ -d "$DEST/Scripts" ] && [ ! -L "$DEST/Scripts" ] && [ -d "$DEST/zaparoo" ] && [ ! -L "$DEST/zaparoo" ] || { echo 'Required FAT directories absent or symlinked' >&2; exit 1; }
DEST=$(cd "$DEST" && pwd -P)
MAIN="$DEST/zaparoo/MiSTer_Zaparoo"
SCRIPT="$DEST/Scripts/4_Shutdown.sh"
INI="$DEST/MiSTer.ini"
[ -f "$INI" ] && [ ! -L "$INI" ] || { echo 'Regular MiSTer.ini required' >&2; exit 1; }
# Only uncommented main= declarations count; require exactly one and its exact path.
SELECTION=$(awk '/^[[:space:]]*main[[:space:]]*=/ {sub(/\r$/, ""); sub(/^[[:space:]]*main[[:space:]]*=[[:space:]]*/, ""); sub(/[[:space:]]*$/, ""); print}' "$INI")
[ "$SELECTION" = zaparoo/MiSTer_Zaparoo ] || { echo 'MiSTer.ini must select only main=zaparoo/MiSTer_Zaparoo' >&2; exit 1; }
[ -f "$MAIN" ] && [ ! -L "$MAIN" ] && [ ! -L "$SCRIPT" ] || { echo 'Custom Main must exist as regular file; no symlinks allowed' >&2; exit 1; }
[ -x "$DEST/Scripts/zaparoo.sh" ] && [ ! -L "$DEST/Scripts/zaparoo.sh" ] || { echo 'Zaparoo service dependency missing' >&2; exit 1; }
[ -w "$DEST/zaparoo" ] && [ -w "$DEST/Scripts" ] || exit 1
(cd "$ROOT" && sha256sum -c SHA256SUMS) || { echo 'Payload checksum mismatch' >&2; exit 1; }
CURRENT=$(sha256sum "$MAIN" | awk '{print $1}')
NEW=d9dc7a2e508debc714c05f616acfc27c19e0aedcbc8e07d9835f79dee793f8c7
# Known local predecessor: earlier shutdown build, not a stock Zaparoo release.
case "$CURRENT" in
  49644c735f205a2a20e090142bec1ab11f27dbe81bce7b569ec64db6696db7ae|042161961d8bf01725ea98815c181adda3444d16621d85e118330bc824e704e4) ;;
  "$NEW") echo 'Already installed; no changes made'; exit 0 ;;
  *) [ "${MISTER_ALLOW_CUSTOM_MAIN:-}" = yes ] || { echo "Unrecognized custom Main SHA256: $CURRENT; review compatibility and explicitly set MISTER_ALLOW_CUSTOM_MAIN=yes" >&2; exit 1; };;
esac
STAMP=$(date -u +%Y%m%dT%H%M%SZ)
BACKUP="$DEST/zaparoo/MiSTer_Zaparoo.pre-shutdown.$STAMP.$$.bak"
[ ! -e "$BACKUP" ] && [ ! -L "$BACKUP" ] || exit 1
cp -p "$MAIN" "$BACKUP"
[ "$(sha256sum "$BACKUP" | awk '{print $1}')" = "$CURRENT" ] || exit 1
TMPMAIN=$(mktemp "$DEST/zaparoo/.MiSTer_Zaparoo.shutdown.XXXXXXXX")
TMPSCRIPT=$(mktemp "$DEST/Scripts/.4_Shutdown.XXXXXXXX")
cleanup() {
  [ "$(readlink -f "$TMPMAIN")" = "$DEST/zaparoo/$(basename "$TMPMAIN")" ] && rm -f -- "$TMPMAIN"
  [ "$(readlink -f "$TMPSCRIPT")" = "$DEST/Scripts/$(basename "$TMPSCRIPT")" ] && rm -f -- "$TMPSCRIPT"
}
trap cleanup EXIT HUP INT TERM
cp "$ROOT/payload/MiSTer_Zaparoo" "$TMPMAIN"
cp "$ROOT/payload/4_Shutdown.sh" "$TMPSCRIPT"
chmod 755 "$TMPMAIN" "$TMPSCRIPT"
[ "$(sha256sum "$TMPMAIN" | awk '{print $1}')" = "$NEW" ] || exit 1
[ "$(sha256sum "$TMPSCRIPT" | awk '{print $1}')" = "$(sha256sum "$ROOT/payload/4_Shutdown.sh" | awk '{print $1}')" ] || exit 1
if [ -f "$SCRIPT" ]; then
  SCRIPT_BACKUP="$DEST/Scripts/4_Shutdown.pre-shutdown.$STAMP.$$.bak"
  [ ! -e "$SCRIPT_BACKUP" ] && [ ! -L "$SCRIPT_BACKUP" ] || exit 1
  cp -p "$SCRIPT" "$SCRIPT_BACKUP"
  echo "Previous shutdown script: $SCRIPT_BACKUP"
fi
# Same-directory renames are atomic. Script first, executable second.
[ "$(if [ -e "$SCRIPT" ]; then readlink -f "$SCRIPT"; else printf "%s" "$SCRIPT"; fi)" = "$DEST/Scripts/4_Shutdown.sh" ] || exit 1
[ "$(readlink -f "$MAIN")" = "$DEST/zaparoo/MiSTer_Zaparoo" ] || exit 1
mv -f -- "$TMPSCRIPT" "$SCRIPT"
mv -f -- "$TMPMAIN" "$MAIN"
trap - EXIT HUP INT TERM
sync
printf 'Installed. Previous custom Main: %s\nRestart MiSTer normally to load the patched custom Main. Shutdown is never triggered by installation.\n' "$BACKUP"
