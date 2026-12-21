pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Keyboard layouts synced with MangoWM (`mmsg dispatch switch_keyboard_layout,<1-based>`).
Singleton {
    id: root

    readonly property bool live: ConfigService.options.liveLayout
    readonly property var layouts: root._normalize(ConfigService.options.keyboardLayouts)
    readonly property bool fromMango: live && MangoService.available
    readonly property bool _watchActive: fromMango
    readonly property string reportedLayout: _reported !== "" ? _reported : MangoService.keyboardLayout

    readonly property int currentIndex: {
        if (fromMango)
            return root._match(reportedLayout);
        return layouts.length > 0 ? Math.max(0, Math.min(_index, layouts.length - 1)) : -1;
    }

    readonly property string currentLabel: {
        const label = layouts[currentIndex]?.label ?? "";
        if (label !== "")
            return label;
        const xkb = String(reportedLayout ?? "").trim();
        return fromMango && xkb !== "" ? xkb.slice(0, 3).toUpperCase() : "?";
    }

    property int _index: 0
    property string _reported: ""

    function switchTo(index) {
        const i = Math.round(Number(index));
        if (!(i >= 0 && i < root.layouts.length))
            return;
        root._index = i;
        if (root.fromMango)
            MangoService.dispatch("switch_keyboard_layout," + (i + 1));
    }

    function next() {
        const n = root.layouts.length;
        if (n === 0)
            return;
        if (root.fromMango && root.currentIndex < 0)
            MangoService.dispatch("switch_keyboard_layout,0");
        else
            root.switchTo((root.currentIndex + 1) % n);
    }

    function _normalize(list) {
        const out = [];
        const n = list?.length ?? 0;
        for (let i = 0; i < n; i++) {
            const e = list[i];
            if (e)
                out.push({ label: String(e.label ?? ""), xkb: String(e.xkb ?? "") });
        }
        return out;
    }

    function _match(name) {
        const k = String(name ?? "").trim().toLowerCase();
        if (k === "") return -1;
        const names = root.layouts.map(l => l.xkb.trim().toLowerCase());
        const exact = names.indexOf(k);
        if (exact >= 0) return exact;
        return names.findIndex(x => x !== "" && (k.startsWith(x) || x.startsWith(k)));
    }

    function _onLayoutLine(line) {
        try {
            const data = JSON.parse(String(line ?? "").trim());
            if (typeof data?.layout === "string") {
                kbWatch.retries = 0;
                root._reported = data.layout;
            }
        } catch (e) {}
    }

    on_WatchActiveChanged: {
        kbRestart.stop();
        kbWatch.retries = 0;
        root._reported = "";
        kbWatch.running = root._watchActive;
    }
    Component.onCompleted: kbWatch.running = root._watchActive

    Process {
        id: kbWatch
        property bool began: false
        property int retries: 0
        property real startedAt: 0
        command: ["mmsg", "watch", "keyboardlayout"]
        stdout: SplitParser { splitMarker: "\n"; onRead: data => root._onLayoutLine(data) }
        onStarted: { kbWatch.began = true; kbWatch.startedAt = Date.now(); }
        onRunningChanged: {
            if (kbWatch.running) return;
            root._reported = "";
            if (!kbWatch.began) return;
            kbWatch.began = false;
            if (!root._watchActive) return;
            if (Date.now() - kbWatch.startedAt > 15000) kbWatch.retries = 0;
            if (kbWatch.retries < 5) {
                kbRestart.interval = Math.min(60000, 5000 * Math.pow(2, kbWatch.retries));
                kbWatch.retries += 1;
                kbRestart.restart();
            }
        }
    }

    Timer {
        id: kbRestart
        interval: 5000
        onTriggered: if (root._watchActive && !kbWatch.running) kbWatch.running = true
    }
}
