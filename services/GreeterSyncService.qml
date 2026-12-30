pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Keeps /var/lib/abricos-greeter/{theme.json,wallpaper.img} and greetd auto-login synced with Abricos.
Singleton {
    id: root

    readonly property var o: ConfigService.options
    readonly property bool syncing: syncProc.running
    readonly property int syncCount: _syncCount
    readonly property string lastNote: _lastNote
    readonly property string _scriptPath: Quickshell.shellPath("scripts/sync-greeter-theme.sh")
    readonly property string _stateDir: Quickshell.env("ABRICOS_GREETER_STATE") || "/var/lib/abricos-greeter"
    readonly property string _defaultUser: {
        const explicit = String(o.greeterDefaultUser ?? "").trim();
        return explicit !== "" ? explicit : (Quickshell.env("USER") || "");
    }
    readonly property string _resolvedWall: {
        const raw = String(o.themeWallpaper ?? "").trim();
        if (raw !== "")
            return ThemePresets.resolveWallpaperPath(raw === "assets/wallpapers/pink.png" ? "assets/wallpapers/cupcake.png" : raw);
        return ThemePresets.wallpaperPath(o.themePreset);
    }
    readonly property string syncKey: [
        o.themePreset, o.colorIslandBg, o.colorCardBg, o.colorBadgeFill,
        o.colorAccent, o.colorBorder, o.colorText, o.colorUrgent,
        o.fontFamily, o.fontScale, o.islandRadius, o.badgeRadius,
        o.borderWidth, o.borderOpacity, o.windowOpacity, o.iconPack,
        o.animationsEnabled,
        o.greeterMonitor, o.greeterAutoLogin, root._defaultUser, "mango_stacking", o.dateLanguage, root._resolvedWall
    ].join("|")

    property bool _ready: false
    property bool _installed: false
    property string _lastSynced: ""
    property string _syncingKey: ""
    property bool _rerun: false
    property bool _escalate: false
    property int _syncCount: 0
    property string _lastNote: ""

    Component.onCompleted: {
        root._ready = true;
        probeProc.running = true;
    }

    onSyncKeyChanged: if (root._ready && root._installed) debounce.restart()

    function syncNow() {
        debounce.stop();
        root._lastSynced = "";
        root._sync(true, false);
    }

    function applyAutoLogin() {
        debounce.stop();
        root._lastSynced = "";
        root._sync(true, true);
    }

    function _payload() {
        return JSON.stringify({
            themePreset: o.themePreset,
            colorIslandBg: o.colorIslandBg,
            colorCardBg: o.colorCardBg,
            colorBadgeFill: o.colorBadgeFill,
            colorAccent: o.colorAccent,
            colorBorder: o.colorBorder,
            colorText: o.colorText,
            colorUrgent: o.colorUrgent,
            fontFamily: o.fontFamily,
            fontScale: o.fontScale,
            islandRadius: o.islandRadius,
            badgeRadius: o.badgeRadius,
            borderWidth: o.borderWidth,
            borderOpacity: o.borderOpacity,
            windowOpacity: o.windowOpacity,
            iconPack: o.iconPack,
            animationsEnabled: !!o.animationsEnabled,
            dateLanguage: o.dateLanguage === "ro" ? "ro" : "en",
            loginMonitor: String(o.greeterMonitor ?? "").trim(),
            autoLogin: !!o.greeterAutoLogin,
            defaultUser: root._defaultUser,
            defaultSession: "mango_stacking"
        }, null, 2);
    }

    function _sync(force, escalate) {
        if (!force && !root._installed) return;
        if (syncProc.running) { root._rerun = true; root._escalate = root._escalate || escalate; return; }
        const key = root.syncKey;
        if (!force && key === root._lastSynced) return;
        root._syncingKey = key;
        const args = ["bash", root._scriptPath, "--strict"];
        if (escalate) args.push("--apply-autologin");
        args.push(root._payload(), root._resolvedWall);
        syncProc.command = args;
        syncProc.running = true;
    }

    Process {
        id: probeProc
        command: ["sh", "-c", "[ -d \"$1\" ] && [ -w \"$1\" ]", "_", root._stateDir]
        onExited: exitCode => {
            root._installed = (exitCode === 0);
            if (root._installed && root._ready) debounce.restart();
        }
    }

    Timer { id: debounce; interval: 400; onTriggered: root._sync(false, false) }

    Process {
        id: syncProc
        stdout: StdioCollector {
            onStreamFinished: {
                const msg = String(this.text || "").trim();
                if (msg !== "") root._lastNote = msg;
            }
        }
        onExited: exitCode => {
            const doneKey = root._syncingKey;
            root._syncingKey = "";
            syncProc.command = [];
            if (exitCode === 0) {
                root._installed = true;
                root._lastSynced = doneKey;
                root._syncCount += 1;
            } else if (exitCode === 2) {
                root._installed = false;
                root._lastNote = "Abricos Login Manager is not installed yet (run 'abricos greeter' to enable greetd).";
            }
            if (root._rerun) {
                const esc = root._escalate;
                root._rerun = false; root._escalate = false;
                if (root._installed || esc) debounce.restart();
            }
        }
    }
}
