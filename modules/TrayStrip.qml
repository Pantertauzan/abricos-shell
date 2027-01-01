import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"
import "../menus"
import "tray"

// Recessed capsule pill displaying active StatusNotifierItem system tray icons (hides when empty).
Rectangle {
    id: root

    property string screenName: ""
    property var barWindow: null
    property var activeItem: null

    visible: trayRepeater.count > 0 || TrayService.hasItems
    implicitWidth: trayRow.implicitWidth + Math.round(8 * Theme.scale)
    implicitHeight: Theme.badgeHeight
    radius: Theme.barItemRadius
    color: Theme.floatingBar ? "transparent" : Theme.barPillBg
    border.width: Theme.floatingBar ? 0 : 1
    border.color: Theme.border

    function toggleItemMenu(item) {
        if (!item || !item.hasMenu || !item.menu) return;
        if (trayMenu.isOpen && root.activeItem === item) { trayMenu.close(); return; }
        root.activeItem = item;
        if (!trayMenu.isOpen)
            trayMenu.open();
    }

    Connections {
        target: TrayService
        function onItemsChanged() {
            if (root.activeItem && !TrayService.contains(root.activeItem))
                trayMenu.close();
        }
    }

    Row {
        id: trayRow
        anchors.centerIn: parent
        spacing: Math.max(2, Math.round(3 * Theme.scale))

        Repeater {
            id: trayRepeater
            model: TrayService.model

            delegate: TrayItemTile {
                id: tile
                required property var modelData
                item: tile.modelData
                menuOpen: trayMenu.isOpen && root.activeItem === tile.modelData
                onMenuRequested: trayItem => root.toggleItemMenu(trayItem)
            }
        }
    }

    LazyMenu {
        id: trayMenu
        menuName: "tray"
        screenName: root.screenName
        keepAlive: true
        prewarm: root.visible
        onClosed: {
            if (!trayMenu.isOpen) root.activeItem = null;
        }
        onUnloaded: {
            if (!trayMenu.isOpen) root.activeItem = null;
        }
        popup: Component {
            TrayMenu {
                menuName: trayMenu.menuName
                screenName: root.screenName
                trayItem: root.activeItem
                anchorItem: root
                barWindow: root.barWindow
            }
        }
    }
}
