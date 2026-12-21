import QtQuick
import Quickshell
import Quickshell.Io
import "AudioCommands.js" as Cmd

// One audio endpoint (default output sink or default input source) driven by a CLI backend.
// Non-visual helper owned by AudioService (two instances: output + input).
Scope {
    id: ch

    property string kind: "sink"               // "sink" | "source"
    property string backend: "none"            // "pipewire" | "pulseaudio" | "none"
    property string placeholderName: "No device"
    property bool pollState: true
    property bool pollName: true

    readonly property bool active: backend === "pipewire" || backend === "pulseaudio"
    readonly property bool available: active && !failed
    property real volume: 1.0
    property bool muted: false
    property string deviceName: placeholderName
    property var devices: []                   // [{ id, name, active }]
    property bool failed: false
    property int failStreak: 0

    property real _pending: -1
    property string _lastDevicesSig: ""
    property int _gen: 0
    property bool _hasName: false
    property bool _warned: false
    // C.UTF-8 keeps "." decimals + English labels while letting GLib (wpctl) print UTF-8 chars.
    readonly property var _env: ({ LC_ALL: "C.UTF-8" })

    onPollStateChanged: if (pollState) refreshState()
    onBackendChanged: {
        _gen++;
        throttle.stop(); _pending = -1;
        const busy = stateProc.running || nameProc.running || listProc.running;
        if (stateProc.running) stateProc.running = false;
        if (nameProc.running) nameProc.running = false;
        if (listProc.running) listProc.running = false;
        nameProc.wantRetry = false; listProc.wantRetry = false;
        failed = false; failStreak = 0; _hasName = false; _warned = false;
        deviceName = placeholderName; devices = []; _lastDevicesSig = "";
        if (active) refreshState();
        if (pollName) { refreshName(); refreshDevices(); }
        if (busy && active) settle.restart();
    }
    onPlaceholderNameChanged: if (!active || !_hasName) deviceName = placeholderName

    function setVolume(v) {
        const n = Number(v);
        volume = isFinite(n) ? Math.max(0, Math.min(1, n)) : 0;
        if (!active) return;
        _pending = volume;
        if (!throttle.running) throttle.start();
    }

    function setMuted(b) {
        muted = !!b;
        if (!active) return;
        Quickshell.execDetached(Cmd.setMuted(backend, kind, muted));
        settle.restart();
    }

    function toggleMute() { setMuted(!muted); }

    function setDefault(id) {
        const targetId = String(id ?? "");
        if (!active || targetId === "") return;
        const picked = ch.devices.find(d => d.id === targetId);
        if (picked) {
            ch._hasName = true; ch.deviceName = picked.name; ch._lastDevicesSig = "";
            ch.devices = ch.devices.map(d => ({ id: d.id, name: d.name, active: d.id === targetId }));
        }
        Quickshell.execDetached(Cmd.setDefault(backend, kind, targetId));
        settle.restart();
    }

    function _run(proc, cmd) {
        if (!active || proc.running) return;
        proc.gen = ch._gen; proc.command = cmd;
        if (proc === stateProc) { stateProc.exited = false; stateProc.began = false; stateProc.code = 0; stateProc.outText = null; }
        proc.running = true;
    }

    function refreshState() { _run(stateProc, Cmd.getState(backend, kind)); }
    function refreshName() { _run(nameProc, Cmd.getName(backend, kind)); }
    function refreshDevices() { _run(listProc, Cmd.listDevices(backend, kind)); }
    function clearDevices() { ch.devices = []; ch._lastDevicesSig = ""; }
    function refresh(withDevices) { refreshState(); refreshName(); if (withDevices || pollName) refreshDevices(); }

    function _warnOnce(msg) {
        if (ch._warned || !msg) return;
        ch._warned = true;
        console.warn("[AudioChannel]", ch.backend, ch.kind, msg);
    }

    function _noteFail(reason) {
        ch.failed = true;
        ch.failStreak++;
        ch._warnOnce(reason);
    }

    function _finishState() {
        if (stateProc.gen !== ch._gen || !stateProc.exited || stateProc.outText === null) return;
        const code = stateProc.code, text = stateProc.outText;
        stateProc.exited = false; stateProc.outText = null;
        if (code !== 0) { ch._noteFail("exit " + code); return; }
        const st = Cmd.parseState(backend, text);
        if (!st) { ch._noteFail("unparsed output"); return; }
        ch.failed = false; ch.failStreak = 0; ch._warned = false;
        if (throttle.running || settle.running) return;
        volume = Math.max(0, Math.min(1, st.volume));
        muted = st.muted;
    }

    function _applyName(text) {
        const name = Cmd.parseName(ch.backend, text);
        if (name !== "") { ch._hasName = true; ch.deviceName = name; }
        else if (!ch.devices.some(d => d.active)) { ch._hasName = false; ch.deviceName = ch.placeholderName; }
    }

    function _applyDevices(text) {
        const list = Cmd.parseDevices(ch.backend, ch.kind, text);
        const sig = Cmd.deviceSig(list);
        if (sig !== ch._lastDevicesSig) { ch._lastDevicesSig = sig; ch.devices = list; }
        const def = list.find(d => d.active);
        if (def && def.name !== "") { ch._hasName = true; ch.deviceName = def.name; }
    }

    Process {
        id: stateProc; property int gen: 0; property int code: 0; property bool exited: false; property bool began: false; property var outText: null
        environment: ch._env
        stdout: StdioCollector { onStreamFinished: { stateProc.outText = this.text; ch._finishState(); } }
        stderr: StdioCollector { onStreamFinished: if (stateProc.gen === ch._gen) ch._warnOnce(String(this.text || "").trim()) }
        onStarted: stateProc.began = true
        onRunningChanged: if (!running && !began && stateProc.gen === ch._gen) ch._noteFail("failed to start")
        onExited: (exitCode, exitStatus) => { stateProc.code = exitStatus === 0 ? exitCode : 1; stateProc.exited = true; ch._finishState(); }
    }
    Process {
        id: nameProc; property int gen: 0; property bool wantRetry: false; environment: ch._env
        stdout: StdioCollector { onStreamFinished: if (nameProc.gen === ch._gen) ch._applyName(this.text) }
        onRunningChanged: if (!running && wantRetry) { wantRetry = false; if (ch.pollName) ch.refreshName(); }
    }
    Process {
        id: listProc; property int gen: 0; property bool wantRetry: false; environment: ch._env
        stdout: StdioCollector { onStreamFinished: if (listProc.gen === ch._gen) ch._applyDevices(this.text) }
        stderr: StdioCollector { onStreamFinished: if (listProc.gen === ch._gen) ch._warnOnce(String(this.text || "").trim()) }
        onExited: exitCode => { if (listProc.gen === ch._gen && exitCode !== 0) ch._warnOnce("list exit " + exitCode); }
        onRunningChanged: if (!running && wantRetry) { wantRetry = false; if (ch.pollName) ch.refreshDevices(); }
    }

    Timer {
        id: throttle
        interval: 80
        onTriggered: {
            if (ch._pending < 0 || !ch.active) return;
            Quickshell.execDetached(Cmd.setVolume(ch.backend, ch.kind, ch._pending));
            ch._pending = -1;
            settle.restart();
        }
    }

    Timer {
        id: settle
        interval: 400
        onTriggered: { ch.refreshState(); if (ch.pollName) { ch.refreshName(); ch.refreshDevices(); } }
    }

    Timer {
        interval: 2500; repeat: true; running: ch.active && ch.pollState
        onTriggered: {
            if (stateProc.running) { stateProc.gen = -1; stateProc.signal(9); ch._noteFail("timed out"); return; }
            ch.refreshState();
        }
    }

    Timer {
        interval: 15000; repeat: true; running: ch.active && ch.pollName
        onTriggered: {
            if (nameProc.running) { nameProc.gen = -1; nameProc.wantRetry = true; nameProc.signal(9); }
            else ch.refreshName();
            if (listProc.running) { listProc.gen = -1; listProc.wantRetry = true; listProc.signal(9); }
            else ch.refreshDevices();
        }
    }
}
