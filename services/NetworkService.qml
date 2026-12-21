pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "network"
import "network/NetworkCommands.js" as NetCmd

// Multi-backend Wi-Fi + wired state (NetworkManager nmcli, iwd iwctl, wpa_supplicant, or ConnMan).
Singleton {
    id: root

    readonly property bool live: ConfigService.options.liveNetwork
    readonly property string backend: _backend
    readonly property string backendLabel: _backendLabel
    readonly property string daemonPath: _daemonPath
    readonly property string wifiDevice: _wifiDevice
    readonly property string wpaCtrlDir: _wpaCtrlDir
    readonly property string conflictWarning: _conflictWarning
    readonly property bool wiredConnected: wired.connected
    readonly property string wiredName: wired.connection
    readonly property bool wifiEnabled: _wifiEnabled
    readonly property var networks: _wifiEnabled ? _networks : []
    readonly property var _activeNet: networks.find(n => n.active) ?? null
    readonly property bool connected: _activeNet !== null
    readonly property string ssid: _activeNet?.ssid ?? ""
    readonly property int strength: _activeNet?.strength ?? 0
    readonly property bool scanning: _scanning
    readonly property bool busy: connector.busy
    readonly property string connectingSsid: connector.connectingSsid
    readonly property string lastError: connector.lastError
    readonly property bool promptOpen: connector.promptOpen
    readonly property string promptSsid: connector.promptSsid
    readonly property bool promptNew: connector.promptNew

    property var _networks: []
    property bool _wifiEnabled: false
    property bool _scanning: false
    property int _scanPollsLeft: 0
    property bool _wantOpenScan: false
    property string _backend: "none"
    property string _backendLabel: "Detecting…"
    property string _daemonPath: ""
    property string _wifiDevice: ""
    property string _wpaCtrlDir: ""
    property string _conflictWarning: ""
    property bool _probed: false
    property bool _broken: false
    property bool _warned: false
    property int _menuOpenCount: 0
    property string _lastListText: ""
    readonly property bool _polling: live && !_broken && (_backend === "nm" || _backend === "connman" || ((_backend === "iwd" || _backend === "wpa") && _wifiDevice !== ""))
    readonly property bool _detailActive: _menuOpenCount > 0
    readonly property bool _needed: root.live || _detailActive

    Component.onCompleted: if (root.live || root._needed) root.redetect()
    on_NeededChanged: if (root._needed && !root._probed) root.redetect()
    onLiveChanged: {
        root._broken = root._warned = false; root._lastListText = ""; connector.clearError();
        if (!root.live) { root._networks = []; root._wifiEnabled = false; root._stopScanState(); connector.closePrompt(); } else root.redetect();
    }
    onWiredConnectedChanged: if (!root.wiredConnected && root._polling && root._needed) root.refresh()

    function _stopScanState() { scanPollTimer.stop(); root._scanPollsLeft = 0; root._scanning = false; root._wantOpenScan = false; }
    function redetect() { if (!detectProc.running) { detectProc.began = false; detectProc.running = true; } }
    function openPrompt(ssid, isNew) { connector.openPrompt(ssid, isNew); }
    function closePrompt() { connector.closePrompt(); }
    function clearError() { connector.clearError(); }
    function connect(ssid, secure) { connector.connect(ssid, secure); }
    function connectWithPassword(ssid, password, hidden) { connector.connectWithPassword(ssid, password, hidden); }

    function setMenuOpen(open) {
        const prev = root._menuOpenCount;
        root._menuOpenCount = Math.max(0, prev + (open ? 1 : -1));
        if (prev === 0 && root._menuOpenCount > 0) {
            root._wantOpenScan = true;
            if (!root._probed || root._backend === "none" || ((root._backend === "iwd" || root._backend === "wpa") && root._wifiDevice === "") || root._conflictWarning !== "")
                root.redetect();
            else { root.refresh(); if (root._wifiEnabled) { root._wantOpenScan = false; root.scan(); } }
        } else if (prev > 0 && root._menuOpenCount === 0) { root._wantOpenScan = false; connector.closePrompt(); }
    }

    function setWifiEnabled(b) {
        if (b && !root.live) ConfigService.set("liveNetwork", true);
        const on = !!b;
        connector.clearError();
        if (!on) { root._stopScanState(); connector.closePrompt(); }
        const cmd = NetCmd.setWifiCmd(root._backend, root._wifiDevice, on, root._wpaCtrlDir);
        if (root._polling && cmd.length > 0 && !connector.runAction(cmd)) return;
        root._wifiEnabled = on;
        if (on) { root._wantOpenScan = true; if (!root._polling) root.redetect(); }
    }
    function toggleWifi() { root.setWifiEnabled(!root._wifiEnabled); }

    function scan() {
        if (root._scanning || !root._wifiEnabled || !root._polling) return;
        const cmd = NetCmd.scanCmd(root._backend, root._wifiDevice, root._wpaCtrlDir);
        if (cmd.length === 0) return;
        root._scanning = true; root._scanPollsLeft = 3; root._lastListText = "";
        if (!scanProc.running) { scanProc.command = cmd; scanProc.running = true; }
        scanPollTimer.restart();
    }

    function disconnect() {
        connector.clearError();
        const cmd = root.ssid !== "" ? NetCmd.disconnectCmd(root._backend, root._wifiDevice, root.ssid, root._wpaCtrlDir) : [];
        if (root._polling && cmd.length > 0) connector.runAction(cmd);
    }

    function _startList(autoRescan) {
        if (!root._wifiEnabled || listProc.running) return;
        const cmd = NetCmd.listCmd(root._backend, root._wifiDevice, !!autoRescan, root._wpaCtrlDir);
        if (cmd.length === 0) return;
        listProc.outText = null; listProc.code = -1;
        listProc.command = cmd; listProc.running = true;
    }

    function refresh() {
        if (!root._polling || (!root._detailActive && root.wiredConnected)) return;
        const rcmd = NetCmd.radioCmd(root._backend, root._wifiDevice, root._wpaCtrlDir);
        if (rcmd.length > 0 && !radioProc.running) { radioProc.command = rcmd; radioProc.running = true; }
        root._startList(root._detailActive && !root._scanning);
    }

    function _warnOnce(msg) { if (!root._warned) console.warn("[NetworkService]", msg); root._warned = true; }
    function _checkStart(proc) {
        if (proc.running) return;
        if (!proc.began) { root._warnOnce("could not start " + root._backendLabel); root._broken = true; root._wifiEnabled = false; }
        proc.began = false;
    }

    function _applyDetect(text) {
        const d = NetCmd.parseDetect(text);
        root._probed = true; root._backend = d.backend; root._backendLabel = d.backendLabel;
        root._daemonPath = d.daemonPath; root._wifiDevice = d.wifiDevice; root._wpaCtrlDir = d.wpaCtrlDir;
        root._conflictWarning = d.conflict; root._broken = false;
        if (d.conflict !== "") root._warnOnce(d.conflict);
        if (root._polling && root._needed) root.refresh();
    }

    function _parseRadio(text) {
        const state = NetCmd.parseRadio(root._backend, text);
        if (connector.busy || state === null) return;
        const was = root._wifiEnabled;
        root._wifiEnabled = state;
        if (root._wifiEnabled && (!was || root._wantOpenScan)) {
            root._startList(false);
            if (root._detailActive || root._wantOpenScan) { root._wantOpenScan = false; root.scan(); }
        }
    }

    function _applyList() {
        if (listProc.outText === null || listProc.code < 0) return;
        const ok = listProc.code === 0, text = listProc.outText;
        listProc.outText = null; listProc.code = -1;
        if (!ok) { root._warnOnce("Wi-Fi scan list failed on " + root._backendLabel); return; }
        if (connector.busy || text === root._lastListText) return;
        root._lastListText = text;
        root._networks = NetCmd.parseList(root._backend, text);
    }

    Process {
        id: detectProc; property bool began: false; command: NetCmd.detectCmd; environment: ({ LC_ALL: "C.UTF-8" })
        stdout: StdioCollector { onStreamFinished: root._applyDetect(this.text) }
        onStarted: detectProc.began = true
        onRunningChanged: if (!running && !began) { root._probed = true; root._backend = "none"; root._backendLabel = "Unavailable"; }
    }
    Process {
        id: radioProc; property bool began: false; environment: ({ LC_ALL: "C.UTF-8" })
        stdout: StdioCollector { onStreamFinished: root._parseRadio(this.text) }
        onStarted: radioProc.began = true; onRunningChanged: root._checkStart(radioProc)
    }
    Process {
        id: listProc; property bool began: false; property var outText: null; property int code: -1; environment: ({ LC_ALL: "C.UTF-8" })
        stdout: StdioCollector { onStreamFinished: { listProc.outText = this.text; root._applyList(); } }
        onStarted: listProc.began = true
        onExited: exitCode => { listProc.code = exitCode; root._applyList(); }
        onRunningChanged: root._checkStart(listProc)
    }
    Process { id: scanProc; environment: ({ LC_ALL: "C.UTF-8" }); onExited: { root._lastListText = ""; root._startList(false); } }

    WifiConnector {
        id: connector
        backend: root._backend; wifiDevice: root._wifiDevice; wpaCtrlDir: root._wpaCtrlDir
        wifiEnabled: root._wifiEnabled; polling: root._polling
        onFinished: startFailed => {
            if (startFailed) root._warnOnce("could not start Wi-Fi helper");
            root._lastListText = ""; root.refresh();
        }
    }

    Timer {
        id: scanPollTimer; interval: 1400; repeat: true
        onTriggered: { root._lastListText = ""; root._startList(false); root._scanPollsLeft -= 1; if (root._scanPollsLeft <= 0) { stop(); root._scanning = false; } }
    }
    Timer { interval: root._detailActive ? 10000 : 20000; repeat: true; triggeredOnStart: true; running: root._polling && root._needed; onTriggered: root.refresh() }
    WiredStatus { id: wired; active: root._needed; useNm: root.live && root.backend === "nm"; detailActive: root._detailActive }
}
