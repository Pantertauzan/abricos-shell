pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Live audio spectrum bars from `cava` (scripts/cava-stream.sh), running only while acquired and playing.
Singleton {
    id: root

    readonly property int barCount: 28
    readonly property bool available: _available
    readonly property bool active: _holders > 0 && SpotifyService.isPlaying && _available
    readonly property var bars: _bars
    readonly property int barsRev: _barsRev

    property int _holders: 0
    property bool _available: true
    property var _bars: _zeros()
    property int _barsRev: 0
    property bool _hasNonZero: false
    property bool _stopping: false
    property bool _sawSignal: false
    property bool _triedPulseFallback: false
    property int _zeroFrames: 0
    property string _backendOverride: ""
    property string _errText: ""
    readonly property string _scriptPath: Quickshell.shellPath("scripts/cava-stream.sh")

    function _zeros() {
        const a = [];
        for (let i = 0; i < root.barCount; i++) a.push(0);
        return a;
    }

    function _resetBars() {
        if (!root._hasNonZero) return;
        root._hasNonZero = false;
        root._bars = root._zeros();
        root._barsRev = (root._barsRev + 1) & 0x3fffffff;
    }

    function acquire() { root._holders += 1; }
    function release() { root._holders = Math.max(0, root._holders - 1); }

    function _sync() {
        if (root.active) {
            if (!cavaProc.running && !retryTimer.running) {
                root._stopping = false;
                root._errText = "";
                root._zeroFrames = 0;
                const cmd = ["bash", root._scriptPath, String(root.barCount), "45"];
                if (root._backendOverride !== "")
                    cmd.push(root._backendOverride);
                cavaProc.command = cmd;
                cavaProc.running = true;
            }
        } else {
            retryTimer.stop();
            root._zeroFrames = 0;
            if (cavaProc.running) {
                root._stopping = true;
                cavaProc.running = false;
            }
            root._resetBars();
        }
    }

    function _onLine(line) {
        if (!root.active) return;
        const parts = String(line ?? "").trim().split(";");
        if (parts.length < 4) return;
        const out = [];
        let nonZero = false;
        for (let i = 0; i < root.barCount; i++) {
            const v = parseInt(parts[i], 10);
            const n = isNaN(v) ? 0 : Math.max(0, Math.min(1, v / 100));
            if (n > 0) nonZero = true;
            out.push(n);
        }

        if (nonZero) {
            root._sawSignal = true;
            root._zeroFrames = 0;
            root._hasNonZero = true;
            root._bars = out;
            root._barsRev = (root._barsRev + 1) & 0x3fffffff;
            return;
        }

        if (root._hasNonZero) {
            root._hasNonZero = false;
            root._bars = out;
            root._barsRev = (root._barsRev + 1) & 0x3fffffff;
        }

        if (!root._sawSignal && !root._triedPulseFallback && root._backendOverride === "") {
            const audible = !AudioService.muted && (!SpotifyService.volumeSupported || SpotifyService.volume > 0.01);
            if (audible) {
                root._zeroFrames += 1;
                if (root._zeroFrames >= 135 && cavaProc.running) {
                    root._triedPulseFallback = true;
                    root._backendOverride = "pulse";
                    root._zeroFrames = 0;
                    root._stopping = true;
                    cavaProc.running = false;
                }
            } else {
                root._zeroFrames = 0;
            }
        }
    }

    Component.onCompleted: root._sync()
    onActiveChanged: root._sync()

    Process {
        id: cavaProc
        stdout: SplitParser { splitMarker: "\n"; onRead: line => root._onLine(line) }
        stderr: StdioCollector { onStreamFinished: root._errText = String(this.text || "").trim() }
        onExited: exitCode => {
            const wasStopping = root._stopping;
            root._stopping = false;
            if (exitCode === 127) {
                root._available = false;
                root._resetBars();
                return;
            }
            if (root.active) {
                if (wasStopping) {
                    Qt.callLater(root._sync);
                    return;
                }
                if (root._errText !== "")
                    console.warn("[CavaService]", root._errText);
                if (!root._sawSignal && root._backendOverride !== "")
                    root._backendOverride = "";
                root._resetBars();
                retryTimer.restart();
            }
        }
    }

    Timer {
        id: retryTimer
        interval: 2500
        onTriggered: root._sync()
    }
}
