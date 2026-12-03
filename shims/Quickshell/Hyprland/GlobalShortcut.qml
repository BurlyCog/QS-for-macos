
// Quickshell.Hyprland shim (macOS) — GlobalShortcut
//
// REAL, via Carbon hot keys (Quickshell.Cocoa.Hotkeys).
//
// macOS has no hyprland_global_shortcuts_v1 protocol, so the Hotkeys
// singleton registers the chord itself with RegisterEventHotKey and
// reports presses and releases per `appid:name`.
//
// Which chord a name gets is defined in src/cocoa/shortcuts.json,
// overlaid by ~/.config/quickshell-macos/shortcuts.json.
//
// DIFFERENCES FROM UPSTREAM:
// A bare modifier cannot be a hot key, so those names remain IPC-only.
// A chord also bound by skhd is left to skhd.
//
// IPC ROUTE:
// Each instance answers on `gs_<appid>_<name>` (characters outside
// [A-Za-z0-9_] are replaced by "_").
//
// Example:
//     qs ipc call gs_quickshell_lock press
//
// `press` emits pressed() then released().
// `down` and `up` emit them separately.
//
// This implementation deliberately does not register shortcuts
// with the Hyprland singleton. Carbon hotkeys and IPC work independently
// of the Hyprland/Yabai-backed window-management shim.

import QtQuick
import Quickshell.Io
import Quickshell.Cocoa as Cocoa

QtObject {
    id: root

    /// Application id the shortcut is registered under.
    property string appid: "quickshell"

    /// Name of the shortcut. Unique per appid.
    property string name: ""

    /// Human readable description.
    property string description: ""

    /// Human readable description of the intended keybind.
    property string triggerDescription: ""

    /// Emitted when the shortcut is triggered.
    signal pressed

    /// Emitted when the shortcut's key is released.
    signal released

    /// The IPC target this instance answers on.
    readonly property string ipcTarget:
        root.name.length === 0
        ? ""
        : ("gs_" + root.appid + "_" + root.name)
            .replace(/[^A-Za-z0-9_]/g, "_")

    // Preserve the original binding for reliable cleanup.
    property var _bound: null

    Component.onCompleted: {
        if (root.name.length === 0)
            return;

        root._bound = [root.appid, root.name];
        Cocoa.Hotkeys.bind(root.appid, root.name);
    }

    Component.onDestruction: {
        if (root._bound !== null) {
            Cocoa.Hotkeys.unbind(
                root._bound[0],
                root._bound[1]
            );
        }
    }

    readonly property Connections _keys: Connections {
        target: Cocoa.Hotkeys

        function onPressed(appid: string, name: string) {
            if (
                root._bound !== null
                && appid === root._bound[0]
                && name === root._bound[1]
            ) {
                root.pressed();
            }
        }

        function onReleased(appid: string, name: string) {
            if (
                root._bound !== null
                && appid === root._bound[0]
                && name === root._bound[1]
            ) {
                root.released();
            }
        }
    }

    readonly property IpcHandler _ipc: IpcHandler {
        target: root.ipcTarget
        enabled: root.ipcTarget.length > 0

        function press(): string {
            root.pressed();
            root.released();
            return "ok";
        }

        function down(): string {
            root.pressed();
            return "ok";
        }

        function up(): string {
            root.released();
            return "ok";
        }
    }
}
