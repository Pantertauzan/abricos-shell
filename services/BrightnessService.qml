pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Screen backlight control via `brightnessctl` and sysfs.
Singleton {
    id: root

    readonly property bool available: _max > 0 && !_missing
    readonly property real brightness: _value
    readonly property string device: _device

    property real _value: 0
    property int _max: 0
    property string _device: ""
    property bool _missing: false
    property bool _sysFailed: false
    property real _pending: -1
    property real _pendingDelta: 0
    readonly property bool _canSysfs: _max > 0 && !_sysFailed && /^[A-Za-z0-9._:-]+$/.test(_device)
    readonly property bool badgeShown: ConfigService.statusBadgeShown("brightness")
    readonly property bool polling: available && badgeShown

    function setBrightness(v) {
        if (!root.available) return;
        const x = Math.max(0.01, Math.min(1, Number(v) || 0));
        root._value = x;
        root._pending = x;
        if (!throttle.running) {
            root._apply();
            throttle.start();
        }
    }

    function changeBrightness(delta) {
        const d = Number(delta) || 0;
        if (!root.available) {
            if (!root._missing) {
                root._pendingDelta += d;
                root.refresh();
            }
            return;
        }
        root.setBrightness(root._value + d);
    }

    function refresh() {
        if (root._missing || throttle.running || settle.running) return;
        if (root._canSysfs) sysFile.reload();
        else if (!getProc.running) getProc.running = true;
    }

    function _apply() {
        if (root._pending < 0) return;
        Quickshell.execDetached(["brightnessctl", "-q", "-c", "backlight", "set", Math.round(root._pending * 100) + "%"]);
        root._pending = -1;
        settle.restart();
    }

    function _applyCur(cur) {
        if (!isFinite(cur) || !(root._max > 0)) return;
        if (!throttle.running && !settle.running)
            root._value = Math.max(0, Math.min(1, cur / root._max));
        if (root._pendingDelta !== 0) {
            const d = root._pendingDelta;
            root._pendingDelta = 0;
            root.setBrightness(root._value + d);
        }
    }

    function _parse(text) {
        const f = String(text ?? "").trim().split("\n")[0].split(",");
        if (f.length < 5) return;
        const rawCur = f[2].trim(), rawMax = f[4].trim();
        if (rawCur === "" || rawMax === "") return;
        const cur = Number(rawCur), max = Number(rawMax);
        if (!isFinite(cur) || !(max > 0)) return;
        root._device = f[0];
        root._max = max;
        root._applyCur(cur);
    }

    FileView {
        id: sysFile
        path: root._canSysfs ? "/sys/class/backlight/" + root._device + "/brightness" : ""
        printErrors: false
        onLoaded: {
            const s = String(sysFile.text() ?? "").trim();
            if (s !== "") root._applyCur(Number(s));
        }
        onLoadFailed: {
            if (sysFile.path === "") return;
            root._sysFailed = true;
            if (!root._missing && !getProc.running) getProc.running = true;
        }
    }

    Process {
        id: getProc
        property bool began: false
        command: ["brightnessctl", "-m", "-c", "backlight"]
        environment: ({ LC_ALL: "C" })
        stdout: StdioCollector { onStreamFinished: root._parse(this.text) }
        onStarted: getProc.began = true
        onExited: exitCode => {
            if (exitCode !== 0 && root._max === 0) {
                root._missing = true;
                root._pendingDelta = 0;
            }
        }
        onRunningChanged: {
            if (getProc.running) return;
            if (!getProc.began) { root._missing = true; root._pendingDelta = 0; }
            getProc.began = false;
        }
    }

    Timer {
        id: throttle
        interval: 80
        onTriggered: {
            if (root._pending >= 0) {
                root._apply();
                throttle.restart();
            }
        }
    }

    Timer { id: settle; interval: 600; onTriggered: root.refresh() }

    onBadgeShownChanged: if (root.badgeShown) root.refresh()
    Component.onCompleted: if (root.badgeShown) root.refresh()

    Timer {
        interval: 3000
        repeat: true
        running: root.polling
        onTriggered: root.refresh()
    }
}
