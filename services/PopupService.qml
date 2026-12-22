pragma Singleton

import QtQuick
import Quickshell

// Tracks the single open drawer/overlay across ALL screens and remembers active tab states.
// Menu ids follow "<menuName>@<screenName>", e.g. "start@DP-1".
Singleton {
    id: root

    property string activeId: ""
    property string settingsTab: "general"
    property string startTab: "home"
    property string quickSubview: ""
    property bool quickAudioOpen: false
    readonly property bool hasOpen: activeId !== ""
    readonly property string activeScreen: {
        const at = activeId.indexOf("@");
        return at >= 0 ? activeId.slice(at + 1) : "";
    }

    function makeId(menuName, screenName) {
        return menuName + "@" + screenName;
    }

    function isOpen(id) {
        return id !== "" && activeId === id;
    }

    function open(id) {
        activeId = id;
    }

    function toggle(id) {
        activeId = (activeId === id) ? "" : id;
    }

    function close() {
        activeId = "";
    }

    function closeIf(id) {
        if (activeId === id)
            activeId = "";
    }

    function openStartTab(tabId, screenName) {
        startTab = tabId || "home";
        activeId = makeId("start", screenName);
    }

    function scheduleGc() {
        gcTimer.restart();
    }

    function _runGc() {
        if (root.activeId === "" && typeof gc === "function")
            gc();
    }

    Timer {
        id: gcTimer
        interval: 300
        onTriggered: root._runGc()
    }

    Timer {
        interval: 300000
        repeat: true
        running: true
        onTriggered: root._runGc()
    }
}
