#!/usr/bin/env bash
# Build and install the Quickshell runtime from this checkout. Safe to re-run.
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell-macos-runtime"
BIN_DIR="$HOME/.local/bin"
AGENTS_DIR="$HOME/Library/LaunchAgents"
LABEL="org.seg6.quickshell"
PLIST="$AGENTS_DIR/$LABEL.plist"
LEGACY_PLIST="$AGENTS_DIR/com.minimal05.quickshell-folio.plist"
UID_NUM="$(id -u)"
CONFIG="${QS_CONFIG:-folio}"
FORMULAE=(qt cli11 cmake ninja pkgconf jq media-control smudge/smudge/nightlight)

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
say() { printf '\n\033[1;36m==>\033[0m %s\n' "$*"; }

[[ "$(uname -s)" == Darwin ]] || die "macOS only — upstream Quickshell supports Linux."
command -v brew >/dev/null 2>&1 || die "Homebrew is required: https://brew.sh"
[[ "$CONFIG" =~ ^[A-Za-z0-9._-]+$ ]] || die "QS_CONFIG must be a configuration name, not a path."
[[ -f "$ROOT/src/tools/qs-build" ]] || die "Run this script from the repository root."

FIRST_INSTALL=1
if [[ -f "$STATE_DIR/installed" ]]; then
    existing_root="$(<"$STATE_DIR/repository-root")"
    [[ "$existing_root" == "$ROOT" ]] || die "Quickshell is installed from $existing_root. Run its uninstall.sh first."
    FIRST_INSTALL=0
fi

backup_path() {
    local path="$1" key="$2"
    rm -rf "$STATE_DIR/$key-before" "$STATE_DIR/$key-existed"
    if [[ -e "$path" || -L "$path" ]]; then
        printf 'yes\n' > "$STATE_DIR/$key-existed"
        ditto "$path" "$STATE_DIR/$key-before"
    else
        printf 'no\n' > "$STATE_DIR/$key-existed"
    fi
}

restore_path() {
    local path="$1" key="$2"
    rm -rf "$path"
    if [[ -f "$STATE_DIR/$key-existed" && "$(<"$STATE_DIR/$key-existed")" == yes ]]; then
        mkdir -p "$(dirname "$path")"
        ditto "$STATE_DIR/$key-before" "$path"
    fi
}

rollback() {
    local status=$?
    trap - EXIT INT TERM
    if (( status != 0 && FIRST_INSTALL )); then
        printf 'Installation failed; restoring generated commands and launch agents.\n' >&2
        launchctl bootout "gui/$UID_NUM" "$PLIST" >/dev/null 2>&1 || true
        restore_path "$PLIST" plist
        restore_path "$LEGACY_PLIST" legacy-plist
        for command in qs qs-start qs-quit qs-dev qs-dots; do
            restore_path "$BIN_DIR/$command" "wrapper-$command"
        done
    fi
    exit "$status"
}

mkdir -p "$STATE_DIR" "$BIN_DIR" "$AGENTS_DIR"
printf '%s\n' "$ROOT" > "$STATE_DIR/repository-root"
if (( FIRST_INSTALL )); then
    backup_path "$PLIST" plist
    backup_path "$LEGACY_PLIST" legacy-plist
    for command in qs qs-start qs-quit qs-dev qs-dots; do
        backup_path "$BIN_DIR/$command" "wrapper-$command"
    done
fi
trap rollback EXIT
trap 'exit 130' INT TERM

say "Installing build and runtime dependencies"
brew install --quiet "${FORMULAE[@]}"

say "Building and signing Quickshell"
"$ROOT/bin/qs" qs-build

say "Installing command wrappers"
for command in qs qs-start qs-quit qs-dev qs-dots; do
    cat > "$BIN_DIR/$command" <<EOF
#!/bin/bash
exec "$ROOT/bin/$command" "\$@"
EOF
    chmod 755 "$BIN_DIR/$command"
done

say "Installing login LaunchAgent"
launchctl bootout "gui/$UID_NUM" "$LEGACY_PLIST" >/dev/null 2>&1 || true
rm -f "$LEGACY_PLIST"
cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array>
    <string>$BIN_DIR/qs-start</string><string>--foreground</string><string>-c</string><string>$CONFIG</string>
  </array>
  <key>EnvironmentVariables</key><dict>
    <key>HOME</key><string>$HOME</string>
    <key>PATH</key><string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$BIN_DIR</string>
    <key>QS_CONFIG</key><string>$CONFIG</string>
  </dict>
  <key>WorkingDirectory</key><string>$ROOT</string>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>LimitLoadToSessionType</key><string>Aqua</string>
  <key>ProcessType</key><string>Interactive</string>
  <key>StandardOutPath</key><string>$HOME/Library/Logs/quickshell.log</string>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/quickshell-error.log</string>
</dict></plist>
EOF
plutil -lint "$PLIST" >/dev/null
launchctl bootout "gui/$UID_NUM" "$PLIST" >/dev/null 2>&1 || true
if [[ -d "$HOME/.config/quickshell/$CONFIG" ]]; then
    launchctl bootstrap "gui/$UID_NUM" "$PLIST"
    launchctl kickstart -k "gui/$UID_NUM/$LABEL"
else
    printf '  note: configuration %q is not installed; startup will begin at the next login after it exists.\n' "$CONFIG"
fi

printf '%s\n' "$CONFIG" > "$STATE_DIR/config"
touch "$STATE_DIR/installed"
trap - EXIT INT TERM

cat <<EOF

Installed Quickshell from: $ROOT
Application bundle:        $ROOT/Quickshell.app
Automatic startup:         $LABEL (qs-start --foreground -c $CONFIG)

Run:       qs -c $CONFIG
Start:     qs-start -c $CONFIG       (detached; logs to ~/Library/Logs/quickshell.log)
Debug:     qs-start --debug -c $CONFIG (foreground log stream)
Switch:    qs-dots list && qs-dots switch <name>
Quit:      qs-quit
Develop:   qs-dev
Uninstall: $ROOT/uninstall.sh

To select another login configuration, rerun with QS_CONFIG=<name> ./install.sh.
EOF
