pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland

// Compositor-agnostic Wayland toplevel & focus tracking via wlr-foreign-toplevel-management.
Singleton {
    id: root

    property int _rev: 0

    readonly property int rev: _rev
    readonly property var activeToplevel: {
        void root._rev;
        return ToplevelManager.activeToplevel ?? null;
    }

    readonly property string focusedMonitor: {
        void root._rev;
        const screens = Array.from(Quickshell.screens ?? []);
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
        return screens.length > 0 && screens[0] ? String(screens[0].name ?? "") : "";
    }

    function _firstScreenName(topScreens, allScreens) {
        if (!topScreens || topScreens.length === 0)
            return "";
        for (let i = 0; i < topScreens.length; i++) {
            const ts = topScreens[i];
            const raw = String(ts?.name ?? "").trim();
            if (raw === "") continue;
            const exact = allScreens.find(s => s && s.name === raw);
            if (exact) return exact.name;
            const lower = raw.toLowerCase();
            const ci = allScreens.find(s => s && String(s.name ?? "").toLowerCase() === lower);
            if (ci) return ci.name;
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
