# QS for macOS

## Overview

This repository builds and installs the macOS Quickshell runtime. It owns the application bundle, command wrappers, code signing, and login startup. It does not include a desktop configuration: Folio is supplied separately by the dotfiles repository.

## Architecture

`Quickshell.app` is installed beside this source checkout rather than copied to `~/Applications`. The bundle, its tools, and the source scripts resolve paths relative to the checkout, which keeps the upstream build model intact. Moving the checkout requires rerunning `./install.sh` so generated wrappers and the LaunchAgent receive the new absolute path.

`org.seg6.quickshell` is the only LaunchAgent installed by this repository. It runs `qs-start -c folio` by default. `qs-start` prepares desktop integration, starts the notification and privacy bridges, and then launches Quickshell.

## Requirements

- macOS
- [Homebrew](https://brew.sh/)
- a Quickshell configuration under `~/.config/quickshell/`; for example, `~/.config/quickshell/folio` supplied by the Folio dotfiles repository

## Installation

```sh
QS_CONFIG=folio ./install.sh
```

The installer installs the required Homebrew formulae, builds Quickshell, assembles and signs `Quickshell.app`, installs `qs`, `qs-start`, `qs-quit`, and `qs-dev` under `~/.local/bin`, and installs the login agent. It starts the agent immediately when the selected configuration already exists. It backs up any files at those generated paths so `uninstall.sh` can restore them.

Ensure `~/.local/bin` is on your `PATH`.

## Configuration

This project does not install or edit Folio. After installing Folio, run it by name:

```sh
qs -c folio
```

Choose a different default startup configuration without editing a plist:

```sh
QS_CONFIG=my-config ./install.sh
```

## Running Quickshell

```sh
qs -c folio          # launch a configuration
qs-start -c folio    # prepare the desktop session, then launch it
qs-quit              # stop the shell and unload its KeepAlive service
qs-dev               # rebuild and restart during runtime development
```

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
