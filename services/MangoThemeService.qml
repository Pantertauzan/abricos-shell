pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Syncs Abricos theme colors to MangoWM borders via scripts/sync-mango-theme.sh.
Singleton {
    id: root

    readonly property var o: ConfigService.options
    readonly property bool enabled: o.syncMangoBorders
    readonly property bool superTab: o.superTabWorkspaceScroll
    readonly property string scriptPath: Quickshell.shellPath("scripts/sync-mango-theme.sh")
    readonly property string syncKey: (enabled
        ? [o.colorBadgeFill, o.colorBorder, o.colorUrgent].join("|")
        : "off") + "|" + (superTab ? "tab1" : "tab0")

    property bool _ready: false
    property string _lastApplied: ""
    property string _pendingKey: ""
    property bool _rerun: false

    Component.onCompleted: {
        root._ready = true;
        if (root.enabled || root.superTab)
            debounce.restart();
    }

    onSyncKeyChanged: {
        if (root._ready)
            debounce.restart();
    }

    function _launch() {
        if (syncProc.running) {
            root._rerun = true;
            return;
        }
        const key = root.syncKey;
        if (key === root._lastApplied)
            return;
        root._pendingKey = key;
        const tabArg = root.superTab ? "1" : "0";
        syncProc.command = root.enabled
            ? ["bash", root.scriptPath, "apply", o.colorBadgeFill, o.colorBorder, o.colorUrgent, tabArg]
            : ["bash", root.scriptPath, "clear", tabArg];
        syncProc.running = true;
    }

    Process {
        id: syncProc
        stderr: StdioCollector {
            onStreamFinished: {
                const err = String(this.text || "").trim();
                if (err !== "")
                    console.warn("[MangoThemeService]", err);
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0)
                root._lastApplied = root._pendingKey;
            else
                console.warn("[MangoThemeService] sync-mango-theme.sh exited with code", exitCode);
            if (root._rerun) {
                root._rerun = false;
                debounce.restart();
            }
        }
    }

    // Batch preset switches (multiple color keys) and color picker drags into one reload.
    Timer {
        id: debounce
        interval: 250
        onTriggered: root._launch()
    }
}
