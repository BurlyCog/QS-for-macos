#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell-macos-install"
APP_SOURCE="$ROOT/Quickshell.app"
APP_DEST="$HOME/Applications/Quickshell.app"
APP_EXE="$APP_DEST/Contents/MacOS/quickshell"
WRAPPER="$HOME/.local/bin/qs"
PLIST="$HOME/Library/LaunchAgents/com.minimal05.quickshell-folio.plist"
CONFIG="$HOME/.config/quickshell/folio"
LABEL="com.minimal05.quickshell-folio"
UID_NUM="$(id -u)"
FORMULAE=(qt cli11 cmake ninja pkgconf jq media-control smudge/smudge/nightlight)

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
say() { printf '\n==> %s\n' "$*"; }
yesno() { [[ "${1:-}" == [yY] || "${1:-}" == [yY][eE][sS] ]]; }

[[ "$(uname -s)" == Darwin ]] || die "macOS only."
command -v brew >/dev/null 2>&1 || die "Homebrew is required."
[[ -x "$ROOT/bin/qs" ]] || die "Run this script from the minimal-05/quickshell-macos repository root."
[[ -f "$ROOT/src/tools/qs-build" ]] || die "Missing fork build script: src/tools/qs-build."
[[ -d "$CONFIG" ]] || die "Folio config not found at $CONFIG. Install Folio first, or edit CONFIG in this script."
[[ ! -e "$STATE_DIR" ]] || die "Install state already exists at $STATE_DIR. Run ./uninstall-qs-macos.sh before reinstalling."

say "Installation plan"
printf '  Source checkout: %s\n' "$ROOT"
printf '  App destination: %s\n' "$APP_DEST"
printf '  Command:         %s\n' "$WRAPPER"
printf '  Startup agent:   %s\n' "$PLIST"
printf '  Folio config:    %s\n' "$CONFIG"
echo "  Quickshell will launch at login and restart if it exits unexpectedly."
echo "  Existing repository build artifacts will be preserved."
echo
read -r -p "Continue? [y/N] " answer
yesno "$answer" || { echo "Cancelled."; exit 0; }

mkdir -p "$STATE_DIR" "$HOME/Applications" "$HOME/.local/bin" "$HOME/Library/LaunchAgents"
printf '%s\n' "$ROOT" > "$STATE_DIR/repository-root"
printf '%s\n' "$APP_DEST" > "$STATE_DIR/app-destination"

backup_path() {
  local path="$1" key="$2"
  if [[ -e "$path" || -L "$path" ]]; then
    printf 'yes\n' > "$STATE_DIR/$key-existed"
    cp -a "$path" "$STATE_DIR/$key-before"
  else
    printf 'no\n' > "$STATE_DIR/$key-existed"
  fi
}
backup_path "$APP_DEST" app
backup_path "$WRAPPER" wrapper
backup_path "$PLIST" plist

rollback() {
  local status=$?
  trap - EXIT INT TERM
  if (( status != 0 )); then
    echo "Installation failed; restoring files changed by this installer..." >&2
    launchctl bootout "gui/$UID_NUM" "$PLIST" >/dev/null 2>&1 || true
    for pair in "app:$APP_DEST" "wrapper:$WRAPPER" "plist:$PLIST"; do
      local key="${pair%%:*}" path="${pair#*:}"
      rm -rf "$path"
      if [[ -f "$STATE_DIR/$key-existed" && "$(cat "$STATE_DIR/$key-existed")" == yes ]]; then
        mkdir -p "$(dirname "$path")"
        cp -a "$STATE_DIR/$key-before" "$path"
      fi
    done
    echo "Rollback attempted. Snapshot retained at $STATE_DIR." >&2
  fi
  exit "$status"
}
trap rollback EXIT
trap 'exit 130' INT TERM

say "Installing build/runtime dependencies"
brew install --quiet "${FORMULAE[@]}"

if [[ ! -x "$APP_SOURCE/Contents/MacOS/quickshell" ]]; then
  say "Building Quickshell using the fork's build pipeline"
  "$ROOT/bin/qs" qs-build
fi
[[ -x "$APP_SOURCE/Contents/MacOS/quickshell" ]] || die "Build did not produce $APP_SOURCE/Contents/MacOS/quickshell."

say "Installing app bundle"
rm -rf "$APP_DEST"
ditto "$APP_SOURCE" "$APP_DEST"
[[ -x "$APP_EXE" ]] || die "Installed app executable is missing."

say "Installing qs command"
cat > "$WRAPPER" <<EOF
#!/bin/bash
exec "$APP_EXE" "\$@"
EOF
chmod 755 "$WRAPPER"

say "Creating login LaunchAgent"
cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>$WRAPPER</string>
    <string>-c</string>
    <string>$CONFIG</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>LimitLoadToSessionType</key>
  <string>Aqua</string>
  <key>ProcessType</key>
  <string>Interactive</string>
  <key>WorkingDirectory</key>
  <string>$ROOT</string>
  <key>EnvironmentVariables</key>
  <dict>
    <key>PATH</key>
    <string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$HOME/.local/bin</string>
    <key>HOME</key>
    <string>$HOME</string>
  </dict>
  <key>StandardOutPath</key>
  <string>$HOME/Library/Logs/quickshell-folio.log</string>
  <key>StandardErrorPath</key>
  <string>$HOME/Library/Logs/quickshell-folio-error.log</string>
</dict>
</plist>
EOF
plutil -lint "$PLIST" >/dev/null
launchctl bootout "gui/$UID_NUM" "$PLIST" >/dev/null 2>&1 || true
launchctl bootstrap "gui/$UID_NUM" "$PLIST"
launchctl kickstart -k "gui/$UID_NUM/$LABEL"

touch "$STATE_DIR/installed"
trap - EXIT INT TERM

printf '\nQuickshell installed.\n'
printf 'App:       %s\n' "$APP_DEST"
printf 'Command:   %s\n' "$WRAPPER"
printf 'Autostart: enabled at login\n'
printf 'Logs:      %s and %s\n' "$HOME/Library/Logs/quickshell-folio.log" "$HOME/Library/Logs/quickshell-folio-error.log"
printf 'Uninstall: ./uninstall-qs-macos.sh\n'
