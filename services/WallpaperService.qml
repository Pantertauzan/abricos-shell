pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Applies desktop wallpapers via swaybg (scripts/set-wallpaper.sh).
Singleton {
    id: root

    readonly property string currentWallpaper: String(ConfigService.options.themeWallpaper ?? "").trim()
    readonly property string lastError: _lastError
    readonly property string _scriptPath: Quickshell.shellPath("scripts/set-wallpaper.sh")

    property string _lastError: ""
    property string _errBuf: ""
    property string _lastApplied: ""
    property string _pendingPath: ""
    property string _runningPath: ""
    property int _restoreAttempts: 0
    property bool _procExited: false
    property bool _errDone: false
    property int _exitCode: 0

    function _normalizeRaw(rawPath) {
        const w = String(rawPath ?? "").trim();
        return w === "assets/wallpapers/pink.png" ? "assets/wallpapers/cupcake.png" : w;
    }

    function applyTheme(name) {
        ConfigService.applyPreset(name);
        const raw = root._normalizeRaw(ThemePresets.wallpaperRaw(name));
        if (raw === "") {
            ConfigService.saveNow();
            return;
        }
        root._restoreAttempts = 0;
        ConfigService.set("themeWallpaper", raw);
        ConfigService.saveNow();
        restoreTimer.stop();
        root.applyRaw(raw);
    }

    function applyRaw(rawPath) {
        const resolved = ThemePresets.resolveWallpaperPath(root._normalizeRaw(rawPath));
        if (resolved === "") return;
        root._lastError = "";
        if (applyProc.running) {
            root._pendingPath = resolved;
            return;
        }
        root._run(resolved);
    }

    function _run(resolvedPath) {
        root._errBuf = "";
        root._procExited = false;
        root._errDone = false;
        root._runningPath = resolvedPath;
        applyProc.command = ["bash", root._scriptPath, resolvedPath, "fill"];
        applyProc.running = true;
    }

    function _finishRun() {
        if (!root._procExited || !root._errDone) return;
        const donePath = root._runningPath;
        root._runningPath = "";
        if (root._exitCode !== 0) {
            root._lastError = root._errBuf || ("Failed to set wallpaper (exit " + root._exitCode + ")");
            console.warn("[WallpaperService]", root._lastError);
            if (root._exitCode !== 1 && root._exitCode !== 127 && root._pendingPath === "" && root._restoreAttempts < 2) {
                root._restoreAttempts += 1;
                root._scheduleRestore(1500);
            }
        } else {
            root._lastError = "";
            root._lastApplied = donePath;
            root._restoreAttempts = 0;
        }
        if (root._pendingPath !== "") {
            const next = root._pendingPath;
            root._pendingPath = "";
            root._run(next);
        }
    }

    function _scheduleRestore(delayMs) {
        const saved = root._normalizeRaw(root.currentWallpaper);
        if (saved === "") return;
        const resolved = ThemePresets.resolveWallpaperPath(saved);
        if (resolved === "" || resolved === root._lastApplied || resolved === root._runningPath)
            return;
        restoreTimer.interval = delayMs;
        restoreTimer.restart();
    }

    Component.onCompleted: root._scheduleRestore(150)
    onCurrentWallpaperChanged: root._scheduleRestore(150)

    Timer {
        id: restoreTimer
        interval: 150
        onTriggered: {
            const saved = root._normalizeRaw(root.currentWallpaper);
            if (saved !== "") root.applyRaw(saved);
        }
    }

    Process {
        id: applyProc
        stderr: StdioCollector {
            onStreamFinished: { root._errBuf = String(this.text || "").trim(); root._errDone = true; root._finishRun(); }
        }
        onExited: exitCode => {
            applyProc.command = [];
            root._exitCode = exitCode;
            root._procExited = true;
            root._finishRun();
        }
    }
}
