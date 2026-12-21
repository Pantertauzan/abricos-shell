pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "audio"
import "audio/AudioCommands.js" as Cmd

// Default output + input (microphone) and per-app audio streams. Auto-detects wpctl or pactl.
Singleton {
    id: root

    readonly property bool live: ConfigService.options.liveAudio
    readonly property string backendSetting: ConfigService.options.audioBackend
    readonly property var availableBackends: _detected
    readonly property bool detecting: detectProc.running
    readonly property string backend: {
        if (!live) return "none";
        if (backendSetting === "auto") return _detected[_autoIndex] ?? _detected[0] ?? "none";
        return _detected.indexOf(backendSetting) >= 0 ? backendSetting : "none";
    }
    readonly property string streamBackend: Cmd.pickStreamBackend(backend, _detected)
    readonly property string backendLabel: Cmd.labels[backend] ?? backend

    readonly property real volume: outCh.volume
    readonly property bool muted: outCh.muted
    readonly property string deviceName: outCh.deviceName
    readonly property var outputs: outCh.devices
    readonly property var outputStreams: outStreams.streams

    readonly property bool inputAvailable: inCh.available
    readonly property real inputVolume: inCh.volume
    readonly property bool inputMuted: inCh.muted
    readonly property string inputName: inCh.deviceName
    readonly property var inputs: inCh.devices
    readonly property var inputStreams: inStreams.streams

    property var _detected: []
    property int _autoIndex: 0
    property int _autoTries: 0
    property int _menuOpenCount: 0
    property int _hotplugLeft: 0
    readonly property bool _detailActive: _menuOpenCount > 0

    Component.onCompleted: if (root.live) root.redetect()
    onLiveChanged: if (root.live && root._detected.length === 0) root.redetect()
    onBackendSettingChanged: { root._autoIndex = 0; root._autoTries = 0; }

    function setMenuOpen(open) {
        const prev = root._menuOpenCount;
        root._menuOpenCount = Math.max(0, prev + (open ? 1 : -1));
        if (prev === 0 && root._menuOpenCount > 0) {
            if (root.live && (root._detected.length === 0 || (outCh.failed && root.backendSetting === "auto")))
                root.redetect();
            outCh.refresh(true);
            inCh.refresh(true);
            outStreams.refresh();
            inStreams.refresh();
        } else if (prev > 0 && root._menuOpenCount === 0) {
            outCh.clearDevices();
            inCh.clearDevices();
            outStreams.clear();
            inStreams.clear();
        }
    }

    function setVolume(v) { outCh.setVolume(v); }
    function changeVolume(delta) { outCh.setVolume(outCh.volume + (Number(delta) || 0)); }
    function toggleMute() { outCh.toggleMute(); }
    function setDefaultOutput(id) { outCh.setDefault(id); }
    function setOutputStreamVolume(id, v) { outStreams.setStreamVolume(id, v); }
    function toggleOutputStreamMute(id) { outStreams.toggleStreamMute(id); }

    function setInputVolume(v) { inCh.setVolume(v); }
    function toggleInputMute() { inCh.toggleMute(); }
    function setDefaultInput(id) { inCh.setDefault(id); }
    function setInputStreamVolume(id, v) { inStreams.setStreamVolume(id, v); }
    function toggleInputStreamMute(id) { inStreams.toggleStreamMute(id); }

    function setBackend(name) { ConfigService.set("audioBackend", name); }

    function refreshDevicesSoon() {
        if (!root.live) return;
        root._hotplugLeft = 3;
        hotplugTimer.restart();
    }

    function redetect() {
        root._autoIndex = 0;
        root._autoTries = 0;
        if (!detectProc.running)
            detectProc.running = true;
    }

    AudioChannel {
        id: outCh
        kind: "sink"
        backend: root.backend
        pollState: root._detailActive || ConfigService.statusBadgeShown("volume")
        pollName: root._detailActive
        placeholderName: !root.live ? "Audio control off" : root.backend === "none" ? "No audio tool found" : "No output device"
        onFailStreakChanged: {
            if (outCh.failStreak === 0) { root._autoTries = 0; return; }
            if (root.backendSetting !== "auto" || outCh.failStreak < 2 || root._detected.length < 2)
                return;
            if (root._autoTries >= root._detected.length - 1)
                return;
            root._autoTries += 1;
            const next = (root._autoIndex + 1) % root._detected.length;
            console.warn("[AudioService]", root.backend, "failed; trying", root._detected[next]);
            root._autoIndex = next;
        }
    }

    AudioChannel {
        id: inCh
        kind: "source"
        backend: root.backend
        pollState: root._detailActive
        pollName: root._detailActive
        placeholderName: !root.live ? "Audio control off" : root.backend === "none" ? "No audio tool found" : "No input device"
    }

    AudioStreams {
        id: outStreams
        kind: "sink"
        streamBackend: root.streamBackend
        poll: root._detailActive
    }

    AudioStreams {
        id: inStreams
        kind: "source"
        streamBackend: root.streamBackend
        poll: root._detailActive
    }

    Timer {
        id: hotplugTimer
        interval: 1200
        repeat: true
        onTriggered: {
            outCh.refresh(root._detailActive);
            if (root._detailActive) inCh.refresh(true);
            root._hotplugLeft -= 1;
            if (root._hotplugLeft <= 0) stop();
        }
    }

    Process {
        id: detectProc
        command: Cmd.detectCommand
        environment: ({ LC_ALL: "C.UTF-8" })
        stdout: StdioCollector {
            onStreamFinished: {
                root._autoIndex = 0;
                root._autoTries = 0;
                root._detected = String(this.text).split("\n").map(s => s.trim())
                    .filter(s => s === "pipewire" || s === "pulseaudio");
                if (root._detected.length === 0)
                    console.warn("[AudioService] neither wpctl nor pactl found; volume stays local");
            }
        }
    }
}
