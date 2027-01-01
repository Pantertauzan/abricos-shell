import QtQuick
import "../services"
import "../components"

// Left Arch icon button on the top bar; toggles the Bar Settings drawer.
Rectangle {
    id: root

    property string screenName: ""
    readonly property string menuId: PopupService.makeId("settings", root.screenName)
    readonly property bool active: PopupService.isOpen(root.menuId)
    readonly property bool hovered: area.containsMouse

    implicitWidth: Theme.floatingBar ? Theme.barHeight : Math.round(Theme.badgeHeight + 6 * Theme.scale)
    implicitHeight: Theme.floatingBar ? Theme.barHeight : Theme.badgeHeight
    radius: Theme.barItemRadius
    color: Theme.floatingBar ? "transparent"
         : (root.active ? Qt.alpha(Theme.text, 0.16) : (area.containsMouse ? Qt.alpha(Theme.text, 0.12) : "transparent"))
    scale: area.pressed ? 0.92 : 1.0

    Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
    Behavior on scale { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing } }

    ThemedIcon {
        anchors.centerIn: parent
        name: "arch"
        size: Math.round(Theme.iconSize * 1.1)
        color: root.active ? Theme.accent : (area.containsMouse ? Theme.text : Theme.accent)
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: PopupService.toggle(root.menuId)
    }
}
