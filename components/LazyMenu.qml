import QtQuick
import Quickshell
import "../services"

// Hosts an AttachedDrawer or CenterOverlay inside a LazyLoader. By default closed menus unload
// after their close animation; set `keepAlive: true` to stay warm after first load, `idleUnloadMs`
// to evict a kept-alive window after being idle (freeing Wayland/EGL buffers), and `prewarm: true`
// to instantiate in the background.
Scope {
    id: root

    property string menuName: ""
    property string screenName: ""
    property Component popup: null
    property bool keepAlive: false
    property bool prewarm: false
    property int idleUnloadMs: 0

    readonly property string menuId: menuName !== "" ? PopupService.makeId(menuName, screenName) : ""
    readonly property bool isOpen: PopupService.isOpen(menuId)
    property bool _alive: false

    signal closed()
    signal unloaded()

    function toggle() { if (menuId !== "") PopupService.toggle(menuId); }
    function open() { if (menuId !== "") PopupService.open(menuId); }
    function close() { PopupService.closeIf(menuId); }

    Component.onCompleted: {
        if (root.isOpen)
            root._alive = true;
        else if (root.prewarm)
            prewarmTimer.start();
    }
    Component.onDestruction: PopupService.closeIf(root.menuId)
    onPrewarmChanged: {
        if (root.prewarm && !root._alive && !root.isOpen)
            prewarmTimer.restart();
        else if (!root.prewarm)
            prewarmTimer.stop();
    }
    onKeepAliveChanged: {
        if (!root.keepAlive) {
            idleUnloadTimer.stop();
            if (!root.isOpen && (!loader.item || !loader.item.visible))
                root._alive = false;
        } else if (root.idleUnloadMs > 0 && !root.isOpen && root._alive) {
            idleUnloadTimer.restart();
        }
    }
    onIdleUnloadMsChanged: {
        if (root.keepAlive && root.idleUnloadMs > 0 && !root.isOpen && root._alive)
            idleUnloadTimer.restart();
        else if (root.idleUnloadMs <= 0)
            idleUnloadTimer.stop();
    }
    onIsOpenChanged: {
        if (root.isOpen) {
            prewarmTimer.stop();
            unloadGuard.stop();
            idleUnloadTimer.stop();
            root._alive = true;
        } else if (root.keepAlive) {
            unloadGuard.stop();
            if (root.idleUnloadMs > 0 && root._alive)
                idleUnloadTimer.restart();
        } else if (!loader.item || !loader.item.visible) {
            unloadGuard.stop();
            idleUnloadTimer.stop();
            root._alive = false;
        } else {
            idleUnloadTimer.stop();
            unloadGuard.restart();
        }
    }

    LazyLoader {
        id: loader
        active: root._alive
        component: root.popup
        onActiveChanged: {
            if (!loader.active) {
                idleUnloadTimer.stop();
                root.unloaded();
                PopupService.scheduleGc();
            }
        }
    }

    Connections {
        target: loader.item
        ignoreUnknownSignals: true
        function onClosed() {
            unloadGuard.stop();
            root.closed();
            if (!root.keepAlive) {
                Qt.callLater(() => {
                    if (root && !root.isOpen && !root.keepAlive)
                        root._alive = false;
                });
            } else if (root.idleUnloadMs > 0 && !root.isOpen && root._alive) {
                idleUnloadTimer.restart();
            }
        }
    }

    Timer {
        id: prewarmTimer
        interval: 150
        onTriggered: if (root.prewarm && !root._alive) root._alive = true
    }

    Timer {
        id: unloadGuard
        interval: Math.max(Theme.durSlow, Theme.durDrawerClose) + 220
        onTriggered: if (!root.isOpen && !root.keepAlive) root._alive = false
    }

    Timer {
        id: idleUnloadTimer
        interval: Math.max(1000, root.idleUnloadMs)
        onTriggered: {
            if (!root.isOpen && root.idleUnloadMs > 0 && root._alive && (!loader.item || !loader.item.visible))
                root._alive = false;
        }
    }
}
