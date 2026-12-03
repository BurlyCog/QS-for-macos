#!/usr/bin/env bash
set -Eeuo pipefail

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell-macos-install"
WRAPPER="$HOME/.local/bin/qs"
PLIST="$HOME/Library/LaunchAgents/com.minimal05.quickshell-folio.plist"
UID_NUM="$(id -u)"
LABEL="com.minimal05.quickshell-folio"

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
[[ -d "$STATE_DIR" && -f "$STATE_DIR/installed" ]] || die "No completed installation state found at $STATE_DIR."
APP_DEST="$(cat "$STATE_DIR/app-destination")"

echo "This will:"
echo "  - unload and remove the Quickshell login LaunchAgent;"
echo "  - stop automatic startup;"
echo "  - remove the installed app from $APP_DEST;"
echo "  - remove ~/.local/bin/qs;"
echo "  - restore any app, wrapper, or LaunchAgent that existed before installation."
echo "It will preserve the source checkout, build directory, Folio config, and Homebrew packages."
echo
read -r -p "Continue? [y/N] " answer
[[ "$answer" == [yY] || "$answer" == [yY][eE][sS] ]] || { echo "Cancelled."; exit 0; }

launchctl bootout "gui/$UID_NUM" "$PLIST" >/dev/null 2>&1 || true

# Stop only this installed bundle's executable.
if pgrep -f "$APP_DEST/Contents/MacOS/quickshell" >/dev/null 2>&1; then
  pkill -TERM -f "$APP_DEST/Contents/MacOS/quickshell" || true
  sleep 1
fi

restore_path() {
  local path="$1" key="$2"
  rm -rf "$path"
  if [[ -f "$STATE_DIR/$key-existed" && "$(cat "$STATE_DIR/$key-existed")" == yes ]]; then
    mkdir -p "$(dirname "$path")"
    cp -a "$STATE_DIR/$key-before" "$path"
  fi
}
restore_path "$APP_DEST" app
restore_path "$WRAPPER" wrapper
restore_path "$PLIST" plist

rm -rf "$STATE_DIR"
printf '\nQuickshell app and autostart have been removed.\n'
printf 'Folio configuration, source checkout, build artifacts, and Homebrew packages were left untouched.\n'
