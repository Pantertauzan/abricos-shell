pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Syncs active Abricos theme colors to Wayfire window titlebars ([pixdecor] + fallback [decoration])
// inside ~/.config/wayfire/wayfire.ini whenever the theme or corner radius changes.
Singleton {
    id: root

    readonly property bool enabled: Boolean(ConfigService.options.syncWayfireTitlebars)
    readonly property string syncKey: [
        root.enabled ? "1" : "0",
        String(ConfigService.options.colorIslandBg ?? ""),
        String(ConfigService.options.colorCardBg ?? ""),
        String(ConfigService.options.colorText ?? ""),
        String(ConfigService.options.colorAccent ?? ""),
        String(ConfigService.options.islandRadius ?? 12)
    ].join("|")

    property string _lastApplied: ""
    property bool _pending: false

    function _toHex(c, fallback) {
        const s = String(c ?? "").trim();
        return /^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(s) ? s : fallback;
    }

    function _runSync() {
        if (!root.enabled)
            return;
        if (proc.running) {
            root._pending = true;
            return;
        }
        const key = root.syncKey;
        if (key === root._lastApplied)
            return;
        root._lastApplied = key;

        const fg = root._toHex(ConfigService.options.colorIslandBg, "#1E2B52");
        const bg = root._toHex(ConfigService.options.colorCardBg, "#28396B");
        const txt = root._toHex(ConfigService.options.colorText, "#F2F5FF");
        const acc = root._toHex(ConfigService.options.colorAccent, "#A9C0FF");
        const rad = Math.max(0, Math.min(20, Math.round(Number(ConfigService.options.islandRadius) || 0)));

        proc.command = [
            "bash",
            Quickshell.shellPath("scripts/sync-wayfire-theme.sh"),
            "--fg", fg,
            "--bg", bg,
            "--fg-text", txt,
            "--bg-text", txt,
            "--button", txt,
            "--accent", acc,
            "--radius", String(rad)
        ];
        proc.running = true;
    }

    onSyncKeyChanged: debounce.restart()
    Component.onCompleted: debounce.restart()

    Connections {
        target: ConfigService
        function onConfigLoaded() {
            root._lastApplied = "";
            debounce.restart();
        }
    }

    Timer {
        id: debounce
        interval: 120
        onTriggered: root._runSync()
    }

    Process {
        id: proc
        onExited: {
            if (root._pending) {
                root._pending = false;
                debounce.restart();
            }
        }
    }
}
