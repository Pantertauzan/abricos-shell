pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Installed font families that are usable as the bar font: scalable (no X11 bitmap .pcf
// fonts such as "Arabic Newspaper") and covering Latin text (no hieroglyph/symbol-only sets,
// whose missing letters Qt would borrow from a random bitmap font). Read once from fontconfig:
//   fc-list --format '%{family[0]}\n' ':scalable=true:lang=en'
// Without fc-list it lazily falls back to Qt.fontFamilies() minus obvious bitmap names, and
// `verified` stays false (Theme then relies on its metric check alone).
Singleton {
    id: root

    readonly property var families: _verified ? _families : _fallback
    readonly property bool verified: _verified          // list came from fontconfig
    readonly property bool loading: _loading

    property var _families: []
    property var _familySet: ({})
    property var _fallback: []
    property bool _verified: false
    property bool _loading: false

    // True when `family` may be used as the bar font (always true until fc-list answered).
    function usable(family) {
        return !root._verified || Object.prototype.hasOwnProperty.call(root._familySet, family);
    }

    function ensureLoaded() {
        if (root._verified) {
            if (root._families.length === 0)
                root._families = root._unique(Object.keys(root._familySet));
            return;
        }
        if (root._fallback.length === 0)
            root.refresh();
    }

    function releaseList() {
        root._families = [];
        root._fallback = [];
    }

    function refresh() {
        if (!root._loading)
            root._loading = true;
    }

    function _loadFallback() {
        if (root._fallback.length > 0)
            return;
        const junk = /\.(pcf|bdf|pfb|pfa|snf)(\.gz)?$|^MUTT ClearlyU|^cursor$/i;
        root._fallback = root._unique(Qt.fontFamilies().filter(f => !junk.test(f)));
    }

    function _unique(list) {
        const seen = Object.create(null);
        const out = [];
        for (const raw of list) {
            const f = String(raw ?? "").trim();
            if (f !== "" && !seen[f]) {
                seen[f] = true;
                out.push(f);
            }
        }
        return out.sort((a, b) => a.localeCompare(b, undefined, { sensitivity: "base" }));
    }

    function _onListText(text) {
        const list = root._unique(String(text ?? "").split("\n").map(l => l.replace(/\\(.)/g, "$1")));
        if (list.length > 0) {
            const set = Object.create(null);
            for (const f of list)
                set[f] = true;
            root._familySet = set;
            root._families = list;
            root._verified = true;
        } else {
            root._verified = false;
            root._loadFallback();
        }
    }

    // Destroyed immediately after parsing so StdioCollector doesn't pin fc-list output in RAM.
    LazyLoader {
        active: root._loading

        Process {
            id: listProc
            property bool began: false
            property bool done: false
            property bool streamDone: false
            command: ["fc-list", "--format", "%{family[0]}\\n", ":scalable=true:lang=en"]
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    root._onListText(this.text);
                    listProc.streamDone = true;
                    if (listProc.done)
                        Qt.callLater(() => { root._loading = false; });
                }
            }
            onStarted: listProc.began = true
            onRunningChanged: {
                if (listProc.running)
                    return;
                if (!listProc.began) {
                    console.warn("[FontService] fc-list not found; font list is unfiltered");
                    root._loadFallback();
                    Qt.callLater(() => { root._loading = false; });
                    return;
                }
                listProc.done = true;
                if (listProc.streamDone)
                    Qt.callLater(() => { root._loading = false; });
            }
        }
    }

    Component.onCompleted: root.refresh()
}
