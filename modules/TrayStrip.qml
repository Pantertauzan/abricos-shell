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
    property Item activeAnchor: null

    visible: trayRepeater.count > 0 || TrayService.hasItems
    implicitWidth: trayRow.implicitWidth + Math.round(10 * Theme.scale)
    implicitHeight: Theme.badgeHeight
    radius: Math.round(implicitHeight / 2)
    color: Theme.barPillBg

    function toggleItemMenu(item, anchor) {
        if (!item || !item.hasMenu || !item.menu) return;
        if (trayMenu.isOpen && root.activeItem === item) { trayMenu.close(); return; }
        root.activeItem = item;
        root.activeAnchor = anchor;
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
                onMenuRequested: (trayItem, anchor) => root.toggleItemMenu(trayItem, anchor)
            }
        }
    }

    LazyMenu {
        id: trayMenu
        menuName: "tray"
        screenName: root.screenName
        onUnloaded: {
            if (!trayMenu.isOpen) { root.activeItem = null; root.activeAnchor = null; }
        }
        popup: Component {
            TrayMenu {
                menuName: trayMenu.menuName
                screenName: root.screenName
                trayItem: root.activeItem
                anchorItem: root.activeAnchor ?? root
                barWindow: root.barWindow
            }
        }
    }
}
