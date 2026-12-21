import QtQuick
import Quickshell
import "../services"

// Hosts an AttachedDrawer or CenterOverlay inside a LazyLoader so closed menus allocate zero
// PanelWindow / swapchain resources until opened, staying alive through the close animation.
Scope {
    id: root

    property string menuName: ""
    property string screenName: ""
    property Component popup: null

    readonly property string menuId: menuName !== "" ? PopupService.makeId(menuName, screenName) : ""
    readonly property bool isOpen: PopupService.isOpen(menuId)
    property bool _alive: false

    signal unloaded()

    function toggle() { if (menuId !== "") PopupService.toggle(menuId); }
    function open() { if (menuId !== "") PopupService.open(menuId); }
    function close() { PopupService.closeIf(menuId); }

    Component.onCompleted: if (root.isOpen) root._alive = true
    Component.onDestruction: PopupService.closeIf(root.menuId)
    onIsOpenChanged: {
        if (root.isOpen) {
            unloadGuard.stop();
            root._alive = true;
        } else if (!loader.item || !loader.item.visible) {
            unloadGuard.stop();
            root._alive = false;
        } else {
            unloadGuard.restart();
        }
    }

    LazyLoader {
        id: loader
        active: root._alive
        component: root.popup
        onActiveChanged: {
            if (!loader.active) {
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
            Qt.callLater(() => {
                if (root && !root.isOpen)
                    root._alive = false;
            });
        }
    }

    Timer {
        id: unloadGuard
        interval: Theme.durSlow + 220
        onTriggered: if (!root.isOpen) root._alive = false
    }
}
