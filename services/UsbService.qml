pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Always-on USB storage auto-mount service backed by scripts/usb-automount.sh (udevadm + udisks2).
// Automatically mounts plugged USB drives and tracks mounted paths for the required bar USB badge.
Singleton {
    id: root

    readonly property var devices: _devices            // [{ dev, disk, label, fstype, size, mount, mounted, mountable }]
    readonly property bool hasUsb: _devices.length > 0
    readonly property int count: _devices.length
    readonly property string primaryMount: {
        for (let i = 0; i < _devices.length; i++)
            if (_devices[i]?.mounted && _devices[i]?.mount) return String(_devices[i].mount);
        return "";
    }
    readonly property string primaryLabel: _devices.length > 0 ? String(_devices[0]?.label ?? "USB") : ""
    readonly property string _scriptPath: Quickshell.shellPath("scripts/usb-automount.sh")

    property var _devices: []
    property string _lastSig: ""
    property int _backoff: 3000

    function openFileManager(target) {
        const arg = String(target ?? root.primaryMount ?? "").trim();
        const cmd = arg !== "" ? ["bash", root._scriptPath, "open", arg]
                               : ["bash", root._scriptPath, "open"];
        Quickshell.execDetached(cmd);
    }

    function ejectPrimary() {
        if (!root.hasUsb || ejectProc.running) return;
        const dev = String(root._devices[0]?.dev ?? "");
        if (dev === "") return;
        ejectProc.command = ["bash", root._scriptPath, "eject", dev];
        ejectProc.running = true;
    }

    function _handleLine(line) {
        const s = String(line ?? "").trim();
        if (s === "" || s === root._lastSig) return;
        let parsed = null;
        try { parsed = JSON.parse(s); } catch (e) { return; }
        if (!Array.isArray(parsed?.devices)) return;
        root._lastSig = s;
        root._devices = parsed.devices;
        root._backoff = 3000;
    }

    Process {
        id: watcher
        command: ["bash", root._scriptPath, "watch"]
        running: true
        stdout: SplitParser { splitMarker: "\n"; onRead: data => root._handleLine(data) }
        onRunningChanged: {
            if (!running) {
                restartTimer.interval = root._backoff;
                restartTimer.restart();
                root._backoff = Math.min(30000, root._backoff * 2);
            }
        }
    }

    Process {
        id: ejectProc
        stdout: SplitParser { splitMarker: "\n"; onRead: data => root._handleLine(data) }
    }

    Timer {
        id: restartTimer
        onTriggered: if (!watcher.running) watcher.running = true
    }
}
