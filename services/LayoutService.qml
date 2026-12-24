pragma Singleton

import QtQuick
import Quickshell

// Configured keyboard layout state (no compositor-specific IPC backend).
Singleton {
    id: root

    readonly property bool live: ConfigService.options.liveLayout
    readonly property var layouts: root._normalize(ConfigService.options.keyboardLayouts)
    readonly property bool available: live && layouts.length > 1

    readonly property int currentIndex: layouts.length > 0 ? Math.max(0, Math.min(_index, layouts.length - 1)) : -1
    readonly property string currentLabel: layouts[currentIndex]?.label ?? ""

    property int _index: 0

    function switchTo(index) {
        const i = Math.round(Number(index));
        if (!(i >= 0 && i < root.layouts.length))
            return;
        root._index = i;
    }

    function next() {
        const n = root.layouts.length;
        if (n === 0)
            return;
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
}
