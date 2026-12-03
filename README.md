# Quickshell macOS installer with login autostart

Run these scripts from the root of the `minimal-05/quickshell-macos` checkout.

## Install

```bash
chmod +x install-qs-macos.sh uninstall-qs-macos.sh
./install-qs-macos.sh
```

The installer:
- installs the fork's Homebrew build/runtime dependencies;
- reuses a valid `Quickshell.app` in the checkout, or runs `bin/qs qs-build` if it is absent;
- copies the app to `~/Applications/Quickshell.app`;
- creates `~/.local/bin/qs`;
- creates and loads `~/Library/LaunchAgents/com.minimal05.quickshell-folio.plist`;
- launches Folio at login and restarts Quickshell if it exits.

Folio must already be installed at `~/.config/quickshell/folio`. The installer does not install or modify Folio, AeroSpace, Karabiner, or other desktop configuration.

The source checkout must remain at its current location while the installed app is used only if you later need to rebuild. The installed app itself is copied into `~/Applications`.

## Verify

```bash
launchctl print gui/$(id -u)/com.minimal05.quickshell-folio
```

Logs:
- `~/Library/Logs/quickshell-folio.log`
- `~/Library/Logs/quickshell-folio-error.log`

## Uninstall

```bash
./uninstall-qs-macos.sh
```

The uninstaller unloads the LaunchAgent, stops the installed Quickshell process, removes the installed app and command, and restores any app/command/LaunchAgent that existed before installation.

It preserves the repository checkout, `build/` directory, Folio configuration, and Homebrew packages.

Installer snapshots are stored in `~/.local/state/quickshell-macos-install/`. Do not remove that directory before uninstalling.
