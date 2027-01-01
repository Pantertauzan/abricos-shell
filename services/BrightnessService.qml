pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Screen and keyboard backlight control via `brightnessctl` and sysfs.
// Always probes once on startup so Quick Settings shows sliders on laptops even when
// the optional bar status badge is hidden; desktops settle immediately with zero polling.
Singleton {
    id: root

    // ── Screen backlight ────────────────────────────────────────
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

    // ── Keyboard backlight ──────────────────────────────────────
    readonly property bool kbdAvailable: _kbdMax > 0 && !_kbdMissing
    readonly property real kbdBrightness: _kbdValue
    readonly property int kbdMax: _kbdMax
    readonly property string kbdDevice: _kbdDevice

    property real _kbdValue: 0
    property int _kbdMax: 0
    property string _kbdDevice: ""
    property bool _kbdMissing: false
    property bool _kbdSysFailed: false
    property real _kbdPending: -1
    property real _kbdPendingDelta: 0
    readonly property bool _kbdCanSysfs: _kbdMax > 0 && !_kbdSysFailed && /^[A-Za-z0-9._:-]+$/.test(_kbdDevice)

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
                root.refreshScreen();
            }
            return;
        }
        root.setBrightness(root._value + d);
    }

    function setKbdBrightness(v) {
        if (!root.kbdAvailable) return;
        const x = Math.max(0, Math.min(1, Number(v) || 0));
        const raw = Math.max(0, Math.min(root._kbdMax, Math.round(x * root._kbdMax)));
        root._kbdValue = root._kbdMax > 0 ? raw / root._kbdMax : 0;
        root._kbdPending = raw;
        if (!kbdThrottle.running) {
            root._applyKbd();
            kbdThrottle.start();
        }
    }

    function changeKbdBrightness(delta) {
        const d = Number(delta) || 0;
        if (!root.kbdAvailable) {
            if (!root._kbdMissing) {
                root._kbdPendingDelta += d;
                root.refreshKbd();
            }
            return;
        }
        let step = d;
        if (root._kbdMax > 0 && root._kbdMax <= 10 && d !== 0) {
            const minStep = 1 / root._kbdMax;
            step = d > 0 ? Math.max(d, minStep) : Math.min(d, -minStep);
        }
        root.setKbdBrightness(root._kbdValue + step);
    }

    function refreshScreen() {
        if (root._missing || throttle.running || settle.running) return;
        if (root._canSysfs) sysFile.reload();
        else if (!getProc.running) getProc.running = true;
    }

    function refreshKbd() {
        if (root._kbdMissing || kbdThrottle.running || kbdSettle.running) return;
        if (root._kbdCanSysfs) kbdSysFile.reload();
        else if (!kbdGetProc.running) kbdGetProc.running = true;
    }

    function refresh() {
        root.refreshScreen();
        root.refreshKbd();
    }

    function _apply() {
        if (root._pending < 0) return;
        Quickshell.execDetached(["brightnessctl", "-q", "-c", "backlight", "set", Math.round(root._pending * 100) + "%"]);
        root._pending = -1;
        settle.restart();
    }

    function _applyKbd() {
        if (root._kbdPending < 0 || root._kbdDevice === "") return;
        Quickshell.execDetached(["brightnessctl", "-q", "-d", root._kbdDevice, "set", String(Math.round(root._kbdPending))]);
        root._kbdPending = -1;
        kbdSettle.restart();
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

    function _applyKbdCur(cur) {
        if (!isFinite(cur) || !(root._kbdMax > 0)) return;
        if (!kbdThrottle.running && !kbdSettle.running)
            root._kbdValue = Math.max(0, Math.min(1, cur / root._kbdMax));
        if (root._kbdPendingDelta !== 0) {
            const d = root._kbdPendingDelta;
            root._kbdPendingDelta = 0;
            root.changeKbdBrightness(d);
        }
    }

    function _parse(text) {
        const f = String(text ?? "").trim().split("\n")[0].split(",");
        if (f.length < 5) return;
        const rawCur = f[2].trim(), rawMax = f[4].trim();
        if (rawCur === "" || rawMax === "") return;
        const cur = Number(rawCur), max = Number(rawMax);
        if (!isFinite(cur) || !(max > 0)) return;
        root._device = f[0].trim();
        root._max = max;
        root._applyCur(cur);
    }

    function _parseKbd(text) {
        const lines = String(text ?? "").trim().split("\n");
        let chosen = null;
        let fallback = null;
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (line === "") continue;
            const f = line.split(",");
            if (f.length < 5) continue;
            const dev = f[0].trim();
            const cur = Number(f[2].trim());
            const max = Number(f[4].trim());
            if (dev === "" || !isFinite(cur) || !(max > 0)) continue;
            if (/kbd_backlight/i.test(dev)) {
                chosen = { dev: dev, cur: cur, max: max };
                break;
            }
            if (!fallback && /keyboard.*backlight|backlight.*kbd|kbd.*led/i.test(dev)) {
                fallback = { dev: dev, cur: cur, max: max };
            }
        }
        const hit = chosen || fallback;
        if (!hit) {
            root._kbdMissing = true;
            root._kbdPendingDelta = 0;
            return;
        }
        root._kbdDevice = hit.dev;
        root._kbdMax = hit.max;
        root._applyKbdCur(hit.cur);
    }

    // ── Screen sysfs & probe ────────────────────────────────────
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
            } else if (exitCode === 0 && root._max === 0) {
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

    Timer { id: settle; interval: 600; onTriggered: root.refreshScreen() }

    // ── Keyboard sysfs & probe ──────────────────────────────────
    FileView {
        id: kbdSysFile
        path: root._kbdCanSysfs ? "/sys/class/leds/" + root._kbdDevice + "/brightness" : ""
        printErrors: false
        onLoaded: {
            const s = String(kbdSysFile.text() ?? "").trim();
            if (s !== "") root._applyKbdCur(Number(s));
        }
        onLoadFailed: {
            if (kbdSysFile.path === "") return;
            root._kbdSysFailed = true;
            if (!root._kbdMissing && !kbdGetProc.running) kbdGetProc.running = true;
        }
    }

    Process {
        id: kbdGetProc
        property bool began: false
        command: ["brightnessctl", "-m", "-c", "leds"]
        environment: ({ LC_ALL: "C" })
        stdout: StdioCollector { onStreamFinished: root._parseKbd(this.text) }
        onStarted: kbdGetProc.began = true
        onExited: exitCode => {
            if (exitCode !== 0 && root._kbdMax === 0) {
                root._kbdMissing = true;
                root._kbdPendingDelta = 0;
            }
        }
        onRunningChanged: {
            if (kbdGetProc.running) return;
            if (!kbdGetProc.began) { root._kbdMissing = true; root._kbdPendingDelta = 0; }
            kbdGetProc.began = false;
        }
    }

    Timer {
        id: kbdThrottle
        interval: 80
        onTriggered: {
            if (root._kbdPending >= 0) {
                root._applyKbd();
                kbdThrottle.restart();
            }
        }
    }

    Timer { id: kbdSettle; interval: 600; onTriggered: root.refreshKbd() }

    onBadgeShownChanged: if (root.badgeShown) root.refresh()
    Component.onCompleted: root.refresh()

    Timer {
        interval: 3000
        repeat: true
        running: root.polling
        onTriggered: root.refreshScreen()
    }
}
