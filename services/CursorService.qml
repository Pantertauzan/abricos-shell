pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Cursor theme discovery + live MangoWM/GTK cursor & Windows middle-click scroll sync.
Singleton {
    id: root

    readonly property var o: ConfigService.options
    readonly property string currentTheme: String(o.cursorTheme ?? "").trim()
    readonly property int currentSize: Math.max(16, Math.min(64, Math.round(Number(o.cursorSize) || 24)))
    readonly property bool middleClickScroll: !!o.middleClickScroll
    readonly property var themes: _themes
    readonly property bool loading: listProc.running
    readonly property string lastNote: _lastNote
    readonly property string scriptPath: Quickshell.shellPath("scripts/sync-cursor.sh")
    readonly property string activeLabel: {
        if (currentTheme === "") return "Default · " + currentSize + "px";
        const found = _themes.find(t => t.id === currentTheme);
        return (found ? found.name : currentTheme) + " · " + currentSize + "px";
    }
    readonly property string syncKey: currentTheme + "|" + currentSize + "|" + (middleClickScroll ? "1" : "0")

    property var _themes: []
    property bool _ready: false
    property bool _loadedOnce: false
    property string _lastApplied: ""
    property string _pendingKey: ""
    property bool _rerun: false
    property bool _forceNext: false
    property string _lastNote: ""

    Component.onCompleted: {
        root._ready = true;
        if (root.currentTheme !== "" || root.currentSize !== 24 || root.middleClickScroll)
            debounce.restart();
    }

    onSyncKeyChanged: if (root._ready) { root._forceNext = true; debounce.restart(); }

    function ensureLoaded() {
        if (!root._loadedOnce && !listProc.running)
            root.refresh();
    }

    function refresh() {
        if (listProc.running) return;
        listProc.command = ["bash", root.scriptPath, "list"];
        listProc.running = true;
    }

    function setTheme(id) {
        const next = String(id ?? "").trim();
        root._forceNext = true;
        if (next === root.currentTheme) { root._lastApplied = ""; debounce.restart(); return; }
        ConfigService.set("cursorTheme", next);
    }

    function setSize(px) {
        ConfigService.set("cursorSize", Math.max(16, Math.min(64, Math.round(Number(px) || 24))));
    }

    function setMiddleClickScroll(on) {
        ConfigService.set("middleClickScroll", !!on);
    }

    function _applyList(text) {
        root._loadedOnce = true;
        const out = [];
        for (const raw of String(text || "").split("\n")) {
            const line = raw.replace(/\r$/, "").trim();
            if (line === "") continue;
            const tab = line.indexOf("\t");
            const id = (tab > 0 ? line.slice(0, tab) : line).trim();
            const name = (tab > 0 ? line.slice(tab + 1) : line).trim() || id;
            if (id !== "") out.push({ id: id, name: name });
        }
        root._themes = out;
    }

    function _launchSync() {
        if (applyProc.running) { root._rerun = true; return; }
        const key = root.syncKey;
        const force = root._forceNext;
        if (!force && key === root._lastApplied) return;
        root._forceNext = false;
        root._pendingKey = key;
        const args = ["bash", root.scriptPath, "apply"];
        if (force) args.push("--force");
        args.push(root.currentTheme, String(root.currentSize), root.middleClickScroll ? "1" : "0");
        applyProc.command = args;
        applyProc.running = true;
    }

    Process {
        id: listProc
        stdout: StdioCollector { onStreamFinished: root._applyList(this.text) }
    }

    Process {
        id: applyProc
        stdout: StdioCollector {
            onStreamFinished: {
                const msg = String(this.text || "").trim();
                if (msg !== "") root._lastNote = msg;
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const err = String(this.text || "").trim();
                if (err !== "") root._lastNote = err;
            }
        }
        onExited: exitCode => {
            applyProc.command = [];
            if (exitCode === 0) root._lastApplied = root._pendingKey;
            else console.warn("[CursorService] sync-cursor.sh exited with code", exitCode);
            if (root._rerun) { root._rerun = false; debounce.restart(); }
        }
    }

    Timer { id: debounce; interval: 220; onTriggered: root._launchSync() }
}
