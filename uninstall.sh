#!/usr/bin/env bash
# Remove only artifacts installed by install.sh; keep source, build output and configs.
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell-macos-runtime"
BIN_DIR="$HOME/.local/bin"
LABEL="org.seg6.quickshell"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LEGACY_PLIST="$HOME/Library/LaunchAgents/com.minimal05.quickshell-folio.plist"
UID_NUM="$(id -u)"

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
[[ -f "$STATE_DIR/installed" ]] || die "No completed Quickshell runtime installation found."
[[ "$(<"$STATE_DIR/repository-root")" == "$ROOT" ]] || die "This installation belongs to $(<"$STATE_DIR/repository-root"). Run that checkout's uninstall.sh."

restore_path() {
    local path="$1" key="$2"
    rm -rf "$path"
    if [[ -f "$STATE_DIR/$key-existed" && "$(<"$STATE_DIR/$key-existed")" == yes ]]; then
        mkdir -p "$(dirname "$path")"
        ditto "$STATE_DIR/$key-before" "$path"
    fi
}

echo "This removes the generated commands, $LABEL, and $ROOT/Quickshell.app."
echo "It preserves this checkout, build/, configurations, Homebrew packages, and macOS permissions."
read -r -p "Continue? [y/N] " answer
[[ "$answer" == [yY] || "$answer" == [yY][eE][sS] ]] || { echo "Cancelled."; exit 0; }

launchctl bootout "gui/$UID_NUM" "$PLIST" >/dev/null 2>&1 || true
pkill -TERM -f "$ROOT/Quickshell.app/Contents/MacOS/quickshell" >/dev/null 2>&1 || true
pkill -TERM -f "$ROOT/Quickshell.app/Contents/Resources/tools/qs-notify-bridge" >/dev/null 2>&1 || true
pkill -TERM -f "$ROOT/Quickshell.app/Contents/Resources/tools/qs-privacy-bridge" >/dev/null 2>&1 || true

restore_path "$PLIST" plist
restore_path "$LEGACY_PLIST" legacy-plist
for command in qs qs-start qs-quit qs-dev qs-dots; do
    restore_path "$BIN_DIR/$command" "wrapper-$command"
done

rm -rf "$ROOT/Quickshell.app"
rm -rf "$STATE_DIR"
echo "Quickshell runtime and automatic startup have been removed."
