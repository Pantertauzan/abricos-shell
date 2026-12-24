pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Compositor-agnostic Wayland toplevel & focus tracking via wlr-foreign-toplevel-management,
// augmented with Wayfire's ipc-rules `output-gain-focus` stream so empty monitors stay tracked.
Singleton {
    id: root

    property int _rev: 0
    property string _ipcMonitor: ""
    property string _hoveredMonitor: ""
    property int _ipcRetries: 0

    readonly property int rev: _rev
    readonly property var activeToplevel: {
        void root._rev;
        return ToplevelManager.activeToplevel ?? null;
    }

    function noteHoveredMonitor(name) {
        const s = String(name ?? "").trim();
        if (s !== "" && s !== root._hoveredMonitor)
            root._hoveredMonitor = s;
    }

    function _matchScreen(rawName, screens) {
        const want = String(rawName ?? "").trim();
        if (want === "") return "";
        const exact = screens.find(s => s && s.name === want);
        if (exact) return exact.name;
        const lower = want.toLowerCase();
        const ci = screens.find(s => s && String(s.name ?? "").toLowerCase() === lower);
        return ci ? ci.name : "";
    }

    function _primaryFallback(screens) {
        if (!screens || screens.length === 0) return "";
        const pref = root._matchScreen(ConfigService.options.greeterMonitor, screens);
        if (pref !== "") return pref;
        const origin = screens.find(s => s && Number(s.x) === 0 && Number(s.y) === 0);
        if (origin && origin.name) return String(origin.name);
        let best = screens[0];
        let bestArea = (Number(best?.width) || 0) * (Number(best?.height) || 0);
        for (let i = 1; i < screens.length; i++) {
            const s = screens[i];
            if (!s) continue;
            const area = (Number(s.width) || 0) * (Number(s.height) || 0);
            if (area > bestArea) {
                best = s;
                bestArea = area;
            }
        }
        return best && best.name ? String(best.name) : "";
    }

    readonly property string focusedMonitor: {
        void root._rev;
        const screens = Array.from(Quickshell.screens ?? []);
        const ipcMatched = root._matchScreen(root._ipcMonitor, screens);
        if (ipcMatched !== "")
            return ipcMatched;
        const active = ToplevelManager.activeToplevel;
        const matched = root._firstScreenName(active?.screens, screens);
        if (matched !== "")
            return matched;
        const tops = ToplevelManager.toplevels?.values ?? [];
        for (let i = 0; i < tops.length; i++) {
            const top = tops[i];
            if (!top || !top.activated) continue;
            const s = root._firstScreenName(top.screens, screens);
            if (s !== "")
                return s;
        }
        const hovered = root._matchScreen(root._hoveredMonitor, screens);
        if (hovered !== "")
            return hovered;
        return root._primaryFallback(screens);
    }

    function _firstScreenName(topScreens, allScreens) {
        if (!topScreens || topScreens.length === 0)
            return "";
        for (let i = 0; i < topScreens.length; i++) {
            const m = root._matchScreen(topScreens[i]?.name, allScreens);
            if (m !== "") return m;
        }
        return "";
    }

    function _isOnScreen(top, screenName) {
        if (!top) return false;
        const topScreens = top.screens;
        const allScreens = Array.from(Quickshell.screens ?? []);
        if (!topScreens || topScreens.length === 0 || allScreens.length <= 1)
            return true;
        const want = String(screenName ?? "").trim().toLowerCase();
        if (want === "")
            return true;
        for (let i = 0; i < topScreens.length; i++) {
            const n = String(topScreens[i]?.name ?? "").trim().toLowerCase();
            if (n === want)
                return true;
        }
        return false;
    }

    function activeTitleForScreen(screenName) {
        void root.rev;
        const active = ToplevelManager.activeToplevel;
        if (active && root._isOnScreen(active, screenName))
            return String(active.title || active.appId || "").trim();
        const tops = ToplevelManager.toplevels?.values ?? [];
        for (let i = 0; i < tops.length; i++) {
            const top = tops[i];
            if (top && top.activated && root._isOnScreen(top, screenName))
                return String(top.title || top.appId || "").trim();
        }
        return "";
    }

    Connections {
        target: ToplevelManager
        function onActiveToplevelChanged() { root._rev++; }
    }

    Connections {
        target: ToplevelManager.toplevels
        function onValuesChanged() { root._rev++; }
    }

    Process {
        id: ipcWatcher
        running: true
        command: ["python3", Quickshell.shellPath("scripts/wayfire-watch-output.py")]
        stdout: SplitParser {
            onRead: line => {
                const name = String(line ?? "").trim();
                if (name !== "") {
                    root._ipcRetries = 0;
                    if (root._ipcMonitor !== name)
                        root._ipcMonitor = name;
                }
            }
        }
        onExited: {
            if (root._ipcRetries < 3) {
                root._ipcRetries++;
                ipcRetryTimer.restart();
            }
        }
    }

    Timer {
        id: ipcRetryTimer
        interval: 2500
        onTriggered: if (!ipcWatcher.running) ipcWatcher.running = true
    }

    Instantiator {
        model: ToplevelManager.toplevels
        onObjectAdded: root._rev++
        onObjectRemoved: root._rev++
        delegate: Connections {
            required property var modelData
            target: modelData ?? null
            function onTitleChanged() { root._rev++; }
            function onAppIdChanged() { root._rev++; }
            function onActivatedChanged() { root._rev++; }
            function onScreensChanged() { root._rev++; }
            function onClosed() { root._rev++; }
        }
    }
}
