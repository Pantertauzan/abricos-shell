pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Independently syncs Quicky theme colors (borders & SSD titlebars) and stacking minimize/unminimize
// animation direction (up when bar is at top, down when bar is at bottom) to mango_stacking via
// scripts/sync-mango-theme.sh. When border sync is disabled, sets border_px=0 to disable borders fully.
Singleton {
    id: root

    readonly property var o: ConfigService.options
    readonly property bool syncBorders: !!o.syncMangoBorders
    readonly property bool syncTitlebars: !!o.syncMangoTitlebars
    readonly property string minimizeDir: Theme.barAtBottom ? "down" : "up"
    readonly property string tbInactiveFg: String(Theme.compositeOver(Theme.cardBg, Theme.textDim))
    readonly property string scriptPath: Quickshell.shellPath("scripts/sync-mango-theme.sh")
    readonly property string _borderKey: syncBorders
        ? ["1", o.colorBadgeFill, o.colorBorder, o.colorUrgent].join("|")
        : "0"
    readonly property string _titlebarKey: syncTitlebars
        ? ["1", o.colorIslandBg, o.colorCardBg, o.colorText, root.tbInactiveFg].join("|")
        : "0"
    readonly property string syncKey: root._borderKey + "::" + root._titlebarKey + "::" + root.minimizeDir

    property bool _ready: false
    property string _lastApplied: ""
    property string _pendingKey: ""
    property bool _rerun: false

    Component.onCompleted: {
        root._ready = true;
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
        syncProc.command = [
            "bash", root.scriptPath, "sync",
            root.syncBorders ? "1" : "0",
            root.syncTitlebars ? "1" : "0",
            o.colorBadgeFill, o.colorBorder, o.colorUrgent,
            o.colorIslandBg, o.colorCardBg, o.colorText, root.tbInactiveFg,
            root.minimizeDir
        ];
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
