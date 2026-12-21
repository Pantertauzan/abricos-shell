import QtQuick
import Quickshell
import Quickshell.Io
import "AudioCommands.js" as Cmd

// Per-application playback ("sink") or capture ("source") stream poller & controller.
// Non-visual helper owned by AudioService; only polls while an audio menu is open.
Scope {
    id: st

    property string kind: "sink"               // "sink" | "source"
    property string streamBackend: "none"      // "pulseaudio" | "pipewire" | "none"
    property bool poll: false
    property var streams: []                   // [{ id, name, icon, volume, muted }]

    readonly property bool active: streamBackend === "pulseaudio" || streamBackend === "pipewire"
    readonly property var _env: ({ LC_ALL: "C.UTF-8" })

    property string _lastSig: ""
    property int _gen: 0
    property var _pendingVols: ({})

    onPollChanged: {
        if (poll)
            refresh();
        else
            clear();
    }

    onStreamBackendChanged: {
        _gen++;
        throttle.stop();
        settle.stop();
        _pendingVols = ({});
        if (listProc.running)
            listProc.running = false;
        clear();
        if (poll && active)
            refresh();
    }

    function clear() {
        st.streams = [];
        st._lastSig = "";
    }

    function refresh() {
        if (!active || !poll || listProc.running)
            return;
        listProc.gen = st._gen;
        listProc.command = Cmd.listStreams(st.streamBackend, st.kind);
        listProc.running = true;
    }

    function setStreamVolume(id, v) {
        const sid = String(id ?? "");
        if (!active || sid === "")
            return;
        const clamped = Math.max(0, Math.min(1, isFinite(Number(v)) ? Number(v) : 0));
        st.streams = st.streams.map(s => s.id === sid
            ? ({ id: s.id, name: s.name, icon: s.icon, volume: clamped, muted: s.muted })
            : s);
        st._lastSig = Cmd.streamSig(st.streams);
        const next = Object.assign({}, st._pendingVols);
        next[sid] = clamped;
        st._pendingVols = next;
        if (!throttle.running)
            throttle.start();
    }

    function toggleStreamMute(id) {
        const sid = String(id ?? "");
        if (!active || sid === "")
            return;
        const found = st.streams.find(s => s.id === sid);
        if (!found)
            return;
        const nextMuted = !found.muted;
        st.streams = st.streams.map(s => s.id === sid
            ? ({ id: s.id, name: s.name, icon: s.icon, volume: s.volume, muted: nextMuted })
            : s);
        st._lastSig = Cmd.streamSig(st.streams);
        Quickshell.execDetached(Cmd.setStreamMuted(st.streamBackend, st.kind, sid, nextMuted));
        settle.restart();
    }

    function _apply(text) {
        if (throttle.running || settle.running)
            return;
        const list = Cmd.parseStreams(st.streamBackend, st.kind, text);
        const sig = Cmd.streamSig(list);
        if (sig !== st._lastSig) {
            st._lastSig = sig;
            st.streams = list;
        }
    }

    Process {
        id: listProc
        property int gen: 0
        environment: st._env
        stdout: StdioCollector {
            onStreamFinished: if (listProc.gen === st._gen) st._apply(this.text)
        }
    }

    Timer {
        id: throttle
        interval: 75
        onTriggered: {
            if (!st.active)
                return;
            const pending = st._pendingVols;
            st._pendingVols = ({});
            for (const sid of Object.keys(pending))
                Quickshell.execDetached(Cmd.setStreamVolume(st.streamBackend, st.kind, sid, pending[sid]));
            settle.restart();
        }
    }

    Timer {
        id: settle
        interval: 450
        onTriggered: if (st.poll) st.refresh()
    }

    Timer {
        interval: 2000
        repeat: true
        running: st.active && st.poll
        onTriggered: {
            if (listProc.running) {
                listProc.gen = -1;
                listProc.signal(9);
                return;
            }
            st.refresh();
        }
    }
}
