pragma Singleton

import QtQuick
import Quickshell

// Which volume level meter to flash, and on which screen.
// Badges/IPC call show("volume", screenName); osd/LevelOsd.qml renders it under the
// bar of that screen and hides it after `hideAfter` ms without changes.
Singleton {
    id: root

    readonly property bool active: _kind !== ""
    readonly property string kind: _kind                   // "" | "volume"
    readonly property string screenName: _screen
    readonly property int hideAfter: 1500

    property string _kind: ""
    property string _screen: ""

    function show(kind, screenName) {
        const k = String(kind ?? "");
        if (k !== "volume") return;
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
