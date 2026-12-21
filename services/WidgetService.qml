pragma Singleton

import QtQuick
import Quickshell
import "ConfigDefaults.js" as Defaults
import "WidgetLayout.js" as Layout

// Persisted desktop/background widget state & layout controller.
// Per-screen widget ID lists only change when widgets are toggled/added/removed or reassigned
// to another screen — dragging or scaling updates geometry in place without recreating delegates.
Singleton {
    id: root

    readonly property bool enabled: Boolean(ConfigService.options.desktopWidgetsEnabled)
    readonly property bool locked: Boolean(ConfigService.options.desktopWidgetsLocked)
    readonly property int screenMargin: Math.max(Theme.edgeMargin * 3, 12)
    readonly property int topInset: Theme.barOuterHeight + screenMargin
    readonly property int framePad: Math.round(14 * Theme.fontScale)

    // Resolved primary monitor for widgets whose `screen` is "" (follows greeterMonitor if connected).
    readonly property string primaryScreenName: {
        const screens = Layout.toArray(Quickshell.screens);
        const pref = String(ConfigService.options.greeterMonitor ?? "").trim();
        if (pref !== "" && screens.some(s => s && s.name === pref))
            return pref;
        return screens.length > 0 && screens[0] ? screens[0].name : "";
    }

    readonly property string screensKey: Layout.toArray(Quickshell.screens).map(s => s ? s.name : "").join(",")

    property var items: []
    property int activeCount: 0
    property int _rev: 0
    property int _structRev: 0
    property string _structureSig: ""
    property var _screenIds: ({})
    property var _byId: ({})

    function _sync() {
        const screens = Layout.toArray(Quickshell.screens).map(s => s ? s.name : "").filter(n => n !== "");
        const st = Layout.buildState(ConfigService.options.desktopWidgets, screens, root.primaryScreenName,
                                     t => WidgetRegistry.meta(t));
        root.items = st.items;
        root._byId = st.byId;
        root.activeCount = st.activeCount;
        root._rev++;
        if (st.sig !== root._structureSig) {
            root._structureSig = st.sig;
            root._screenIds = st.perScreen;
            root._structRev++;
        }
    }

    function idsForScreen(screenName) {
        void root._structRev;
        return (screenName && Object.prototype.hasOwnProperty.call(root._screenIds, screenName))
            ? root._screenIds[screenName] : [];
    }
    function hasWidgetsOnScreen(screenName) { return idsForScreen(screenName).length > 0; }

    function widgetById(id) {
        void root._rev;
        return (id && Object.prototype.hasOwnProperty.call(root._byId, id)) ? root._byId[id] : null;
    }

    function firstOfType(type) {
        void root._rev;
        for (let i = 0; i < root.items.length; i++) {
            if (root.items[i].type === type)
                return root.items[i];
        }
        return null;
    }

    function pixelPos(normX, normY, screenW, screenH, itemW, itemH) {
        return Layout.pixelPos(normX, normY, screenW, screenH, itemW, itemH, root.screenMargin, root.topInset);
    }

    function normPos(px, py, screenW, screenH, itemW, itemH) {
        return Layout.normPos(px, py, screenW, screenH, itemW, itemH, root.screenMargin, root.topInset);
    }

    function _commit(next, immediate) {
        ConfigService.set("desktopWidgets", next);
        if (immediate) ConfigService.saveNow();
    }

    function _update(id, patchFn, immediate) {
        if (!id || !Object.prototype.hasOwnProperty.call(root._byId, id)) return;
        _commit(root.items.map(w => w.id === id ? patchFn(Object.assign({}, w)) : Object.assign({}, w)), immediate);
    }

    function setEnabled(on) { ConfigService.set("desktopWidgetsEnabled", Boolean(on)); ConfigService.saveNow(); }
    function toggleEnabled() { setEnabled(!root.enabled); }
    function setLocked(on) { ConfigService.set("desktopWidgetsLocked", Boolean(on)); ConfigService.saveNow(); }
    function toggleLocked() { setLocked(!root.locked); }

    function moveWidget(id, nx, ny) {
        _update(id, w => { w.x = Layout.clamp01(nx); w.y = Layout.clamp01(ny); return w; }, true);
    }

    function setWidgetScale(id, scale) {
        _update(id, w => { w.scale = Layout.clampScale(scale, WidgetRegistry.meta(w.type)); return w; }, false);
    }

    function setWidgetScreen(id, screen) {
        _update(id, w => { w.screen = String(screen ?? "").trim(); return w; }, true);
    }

    function setWidgetEnabled(id, on) {
        _update(id, w => { w.enabled = Boolean(on); return w; }, true);
    }

    function addWidget(type, screen) {
        const m = WidgetRegistry.meta(type);
        if (!m) return "";
        let n = 1;
        while (Object.prototype.hasOwnProperty.call(root._byId, type + "-" + n)) n++;
        const id = type + "-" + n;
        const next = root.items.map(w => Object.assign({}, w));
        next.push({ id: id, type: type, screen: String(screen ?? "").trim(),
                    x: m.defaultX ?? 0.5, y: m.defaultY ?? 0.14, scale: m.defaultScale ?? 1.0, enabled: true });
        _commit(next, true);
        return id;
    }

    function setTypeEnabled(type, on) {
        const want = Boolean(on);
        const matches = root.items.filter(w => w.type === type);
        if (matches.length === 0) {
            if (want) addWidget(type, "");
            return;
        }
        if (want) {
            setWidgetEnabled(matches[0].id, true);
        } else {
            _commit(root.items.map(w => w.type === type
                ? Object.assign({}, w, { enabled: false }) : Object.assign({}, w)), true);
        }
    }

    function resetWidget(id) {
        _update(id, w => {
            const m = WidgetRegistry.meta(w.type);
            w.x = m ? (m.defaultX ?? 0.5) : 0.5;
            w.y = m ? (m.defaultY ?? 0.14) : 0.14;
            w.scale = m ? (m.defaultScale ?? 1.0) : 1.0;
            return w;
        }, true);
    }

    function resetAll() { _commit(Defaults.clone(Defaults.values.desktopWidgets), true); }

    Component.onCompleted: _sync()
    onPrimaryScreenNameChanged: _sync()
    onScreensKeyChanged: _sync()

    Connections {
        target: ConfigService.options
        function onDesktopWidgetsChanged() { root._sync(); }
    }

    Connections {
        target: ConfigService
        function onConfigLoaded() { root._sync(); }
    }
}
