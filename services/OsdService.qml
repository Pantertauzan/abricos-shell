pragma Singleton

import QtQuick
import Quickshell

// Which level meter (volume / brightness / kbdBrightness) to flash, and on which screen.
// Badges call show(kind, screenName) after a scroll; osd/LevelOsd.qml renders it under the
// window-title island of that screen and hides it after `hideAfter` ms without changes.
Singleton {
    id: root

    readonly property bool active: _kind !== ""
    readonly property string kind: _kind                   // "" | "volume" | "brightness" | "kbdBrightness"
    readonly property string screenName: _screen
    readonly property int hideAfter: 1500

    property string _kind: ""
    property string _screen: ""

    function show(kind, screenName) {
        const k = String(kind ?? "");
        if (k === "") return;
        root._screen = String(screenName ?? "");
        root._kind = k;
        hideTimer.restart();
    }

    Timer {
        id: hideTimer
        interval: root.hideAfter
        onTriggered: root._kind = ""
    }
}
