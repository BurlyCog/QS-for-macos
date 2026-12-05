# QS for macOS

## Overview

This repository builds and installs the macOS Quickshell runtime. It owns the application bundle, command wrappers, code signing, and login startup. It does not include desktop configurations: Folio and other dots are supplied separately.

## Architecture

`Quickshell.app` is installed beside this source checkout rather than copied to `~/Applications`. The bundle, its tools, and the source scripts resolve paths relative to the checkout, which keeps the upstream build model intact. Moving the checkout requires rerunning `./install.sh` so generated wrappers and the LaunchAgent receive the new absolute path.

`org.seg6.quickshell` is the only LaunchAgent installed by this repository. It runs `qs-start --foreground` with the selected configuration. `qs-start` prepares desktop integration, starts the notification and privacy bridges, and then launches Quickshell.

## Requirements

- macOS
- [Homebrew](https://brew.sh/)
- One or more Quickshell configurations under `~/.config/quickshell/<name>/shell.qml`; for example, `~/.config/quickshell/folio/shell.qml` supplied by the dotfiles repository

## Installation

```sh
QS_CONFIG=folio ./install.sh
```

The installer installs the required Homebrew formulae, builds Quickshell, assembles and signs `Quickshell.app`, installs `qs`, `qs-start`, `qs-quit`, `qs-dev`, and `qs-dots` under `~/.local/bin`, and installs the login agent. It starts the agent immediately when the selected configuration already exists. It backs up any files at those generated paths so `uninstall.sh` can restore them.

Ensure `~/.local/bin` is on your `PATH`.

## Configuration discovery and switching

Quickshell configurations are discovered as direct child directories of `~/.config/quickshell` containing a `shell.qml` entry point. Discovery is read-only: finding a configuration never enables it.

```sh
qs-dots list
qs-dots current
qs-dots switch nord
```

Switching validates the target, stops the current managed session, updates the existing LaunchAgent's selected configuration, and starts the new one. Only the configuration selected in the LaunchAgent is managed by this workflow; do not use this command to manage unrelated manually launched Quickshell instances.

The manager does not install dotfiles or modify configuration contents. Use the dotfiles repository to install or remove configurations.

## Running Quickshell

```sh
qs -c folio                    # launch a configuration directly
qs-start -c folio              # start detached; terminal remains usable
qs-start --debug -c folio      # run in foreground and stream logs here
qs-quit                        # stop the shell and unload its KeepAlive service
qs-dev                         # rebuild and restart during runtime development
```

Detached `qs-start` output is written to `~/Library/Logs/quickshell.log` by default. Override the destination with `QS_LOG_FILE=/path/to/file`. The LaunchAgent uses the internal `--foreground` mode so launchd supervises the shell process and can restart it if it exits unexpectedly.

A configuration-only QML edit needs a shell restart; it does not need `qs-dev`.

## Automatic startup

The installer creates `~/Library/LaunchAgents/org.seg6.quickshell.plist`. It runs at login, restarts on unexpected exit, and logs to:

- `~/Library/Logs/quickshell.log`
- `~/Library/Logs/quickshell-error.log`

Inspect it with:

```sh
launchctl print gui/$(id -u)/org.seg6.quickshell
```

## Permissions and code signing

macOS privacy grants are tied to code identity. For permissions to survive a rebuild, create and use a stable signing identity as described in [PLATFORM.md](PLATFORM.md#tcc-identity):

```sh
export QS_CODESIGN_IDENTITY="Quickshell Dev"
./install.sh
```

Without it the bundle is ad-hoc signed and macOS may require permissions again after each rebuild.

## Development

`qs-dev` rebuilds, re-bundles, signs, and restarts Quickshell. Use `qs-dev --no-build` after changing a bundled tool script or shim. See [PLATFORM.md](PLATFORM.md) for porting and runtime details.

## Updating

Pull or otherwise update this checkout, then rerun `./install.sh`. The build is incremental. Rerun it after moving the checkout as well.

## Uninstallation

```sh
./uninstall.sh
```

This unloads the LaunchAgent, stops Quickshell and its bridges, removes the repository-local bundle and generated wrappers, and restores any files that were replaced. It preserves the source checkout, `build/`, Folio and other configurations, Homebrew packages, and macOS privacy settings.
