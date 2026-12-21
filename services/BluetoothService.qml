pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth

// Bluetooth via BlueZ over DBus (Quickshell.Bluetooth) + scripts/bt-helper.sh daemon detection & agent.
Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null && adapter !== undefined
    readonly property bool enabled: adapter?.enabled ?? false
    readonly property bool blocked: (available && adapter.state === BluetoothAdapterState.Blocked) || _rfkillBlocked
    readonly property bool discovering: (adapter?.discovering ?? false) || scanTimer.running
    readonly property string busyAddress: _busyAddr
    readonly property string helperPath: Quickshell.shellPath("scripts/bt-helper.sh")

    readonly property string daemonName: _daemonInstalled ? "BlueZ" : "None"
    readonly property string daemonPath: _daemonPath
    readonly property bool daemonActive: _daemonActive
    readonly property bool daemonInstalled: _daemonInstalled
    readonly property bool rfkillBlocked: _rfkillBlocked
    readonly property string backendLabel: !_daemonInstalled ? "BlueZ not installed"
        : _daemonActive ? "BlueZ · active" : "BlueZ · inactive"

    readonly property var devices: {
        if (!root.enabled) return [];
        const all = root.adapter?.devices?.values ?? [];
        const named = d => d.name && d.name.replace(/-/g, ":").toUpperCase() !== String(d.address).toUpperCase();
        return all.filter(d => d && (d.paired || d.connected || named(d)))
                  .sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired)
                                  || String(a.name).localeCompare(String(b.name)));
    }
    readonly property var connectedDevices: devices.filter(d => d.connected)
    readonly property bool connected: connectedDevices.length > 0
    readonly property string connectedName: connected ? connectedDevices[0].name : ""
    readonly property int connectedBattery: {
        for (let i = 0; i < connectedDevices.length; i++) {
            const d = connectedDevices[i];
            if (d && d.batteryAvailable && isFinite(Number(d.battery))) {
                const raw = Number(d.battery);
                return Math.max(0, Math.min(100, Math.round(raw <= 1 ? raw * 100 : raw)));
            }
        }
        return -1;
    }
    readonly property string connectedBatteryText: connectedBattery >= 0 ? (connectedBattery + "%") : ""

    property string _daemonPath: ""
    property bool _daemonActive: false
    property bool _daemonInstalled: false
    property bool _rfkillBlocked: false
    property string _busyAddr: ""
    property string _busyMode: ""
    property var _busyDev: null
    property int _menuOpenCount: 0

    Component.onCompleted: root.redetect()
    onConnectedChanged: if (root.connected) AudioService.refreshDevicesSoon()
    onEnabledChanged: {
        if (root.enabled && root._menuOpenCount > 0 && root.devices.length === 0) root.scan();
        else if (!root.enabled) root.stopScan();
    }

    function redetect() {
        if (!detectProc.running) detectProc.running = true;
    }

    function _applyDetect(text) {
        let bin = "", unit = "", cli = "", active = false, soft = false, hard = false;
        for (const raw of String(text ?? "").split("\n")) {
            const idx = raw.indexOf("=");
            if (idx <= 0) continue;
            const k = raw.slice(0, idx).trim();
            const v = raw.slice(idx + 1).trim();
            if (k === "daemon_bin") bin = v;
            else if (k === "unit_path") unit = v;
            else if (k === "cli_bin") cli = v;
            else if (k === "service_active") active = (v === "1");
            else if (k === "rfkill_soft") soft = (v === "1");
            else if (k === "rfkill_hard") hard = (v === "1");
        }
        root._daemonPath = bin || unit || cli;
        root._daemonInstalled = (bin !== "" || unit !== "" || cli !== "");
        root._daemonActive = active || root.available;
        root._rfkillBlocked = soft || hard;
    }

    function setMenuOpen(open) {
        const prev = root._menuOpenCount;
        root._menuOpenCount = Math.max(0, prev + (open ? 1 : -1));
        if (prev === 0 && root._menuOpenCount > 0) {
            root.redetect();
            if (root.enabled && root.devices.length === 0) root.scan();
        } else if (prev > 0 && root._menuOpenCount === 0) {
            root.stopScan();
        }
    }

    function setEnabled(b) {
        const on = !!b;
        if (on && root._rfkillBlocked) {
            if (!unblockProc.running) unblockProc.running = true;
            return;
        }
        if (!root.available) {
            if (on && !unblockProc.running) unblockProc.running = true;
            return;
        }
        if (!on) root.stopScan();
        root.adapter.enabled = on;
    }
    function toggle() { root.setEnabled(!root.enabled); }

    function scan() {
        if (!root.available || !root.enabled || btProc.running) return;
        root.adapter.discovering = true;
        scanTimer.restart();
    }

    function stopScan() {
        scanTimer.stop();
        if (root.available && root.adapter.discovering) root.adapter.discovering = false;
        stopEnforceTimer.restart();
    }

    function toggleScan() {
        if (root.discovering) root.stopScan();
        else root.scan();
    }

    function _addrOf(d) { return String(d?.address ?? "").trim(); }

    function toggleDevice(d) {
        if (!d || btProc.running) return;
        const addr = root._addrOf(d);
        if (addr === "") return;
        root.stopScan();
        root._busyDev = d;
        root._busyAddr = addr;
        if (d.connected) {
            root._busyMode = "disconnect";
            btProc.command = ["bash", root.helperPath, "disconnect", addr];
        } else {
            root._busyMode = d.paired ? "connect" : "pair";
            d.trusted = true;
            btProc.command = ["bash", root.helperPath, "connect", addr];
        }
        btProc.running = true;
    }

    function forgetDevice(d) {
        if (!d || btProc.running) return;
        const addr = root._addrOf(d);
        if (addr === "") return;
        root.stopScan();
        root._busyDev = d;
        root._busyAddr = addr;
        root._busyMode = "forget";
        btProc.command = ["bash", root.helperPath, "forget", addr];
        btProc.running = true;
    }

    function stateText(d) {
        if (!d) return "";
        const isBusy = root._busyAddr !== "" && root._addrOf(d) === root._busyAddr;
        if (isBusy) {
            if (root._busyMode === "pair") return "Pairing…";
            if (root._busyMode === "connect") return "Connecting…";
            if (root._busyMode === "disconnect") return "Disconnecting…";
            if (root._busyMode === "forget") return "Removing…";
        }
        if (d.pairing) return "Pairing…";
        if (d.state === BluetoothDeviceState.Connecting) return "Connecting…";
        if (d.state === BluetoothDeviceState.Disconnecting) return "Disconnecting…";
        if (d.connected) return d.batteryAvailable ? Math.round(d.battery * 100) + "%" : "Connected";
        return d.paired ? "Paired" : "";
    }

    Process {
        id: detectProc
        command: ["bash", root.helperPath, "detect"]
        stdout: StdioCollector { onStreamFinished: root._applyDetect(this.text) }
    }

    Process {
        id: unblockProc
        command: ["bash", root.helperPath, "unblock"]
        onExited: {
            root.redetect();
            if (root.available) root.adapter.enabled = true;
        }
    }

    Process {
        id: btProc
        onExited: exitCode => {
            const d = root._busyDev;
            const mode = root._busyMode;
            root._busyDev = null; root._busyAddr = ""; root._busyMode = "";
            if (exitCode === 127 && d) {
                if (mode === "disconnect") d.disconnect();
                else if (mode === "forget" && typeof d.forget === "function") d.forget();
                else { d.trusted = true; if (d.paired) d.connect(); else d.pair(); }
            }
            if (mode === "connect" || mode === "pair") AudioService.refreshDevicesSoon();
        }
    }

    Process { id: scanOffProc; command: ["bash", root.helperPath, "scan-off"] }

    Timer {
        id: stopEnforceTimer; interval: 350
        onTriggered: {
            if (root.available && root.adapter.discovering) {
                root.adapter.discovering = false;
                if (!scanOffProc.running) scanOffProc.running = true;
            }
        }
    }

    Timer { id: scanTimer; interval: 12000; onTriggered: root.stopScan() }
}
