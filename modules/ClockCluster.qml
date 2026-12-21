import QtQuick
import "../services"
import "../components"

// Clock & date readout on the right side of the top bar; clicking opens the Start Menu Dashboard.
Rectangle {
    id: root

    property string screenName: ""
    readonly property string formatted: TimeService.format(ConfigService.options.clockFormat || "HH:mm dd/MM/yyyy")

    implicitWidth: label.implicitWidth + Math.round(14 * Theme.scale)
    implicitHeight: Theme.badgeHeight
    radius: Theme.barItemRadius
    color: area.containsMouse ? Qt.alpha(Theme.text, 0.14) : "transparent"

    Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }

    StyledText {
        id: label
        anchors.centerIn: parent
        text: root.formatted
        font.pixelSize: Math.max(10, Theme.fontSize - 1)
        font.weight: Font.Medium
        color: Theme.text
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: PopupService.openStartTab("home", root.screenName)
    }
}
