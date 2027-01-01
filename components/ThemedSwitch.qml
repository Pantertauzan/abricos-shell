import QtQuick
import "../services"

// Controlled Android 16 / M3 Expressive switch: larger thumb when ON, smaller thumb when OFF.
Item {
    id: root

    property bool checked: false
    signal toggled(bool checked)

    implicitWidth: Math.round(46 * Theme.fontScale)
    implicitHeight: Math.round(26 * Theme.fontScale)
    opacity: enabled ? 1.0 : 0.4

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? Theme.badgeFill : Theme.surface
        border.width: root.checked ? 0 : 1.5
        border.color: Qt.alpha(Theme.text, 0.30)

        Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
        Behavior on border.color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }

        Rectangle {
            id: thumb
            readonly property real baseSize: root.checked
                ? Math.round(20 * Theme.fontScale)
                : Math.round(14 * Theme.fontScale)
            readonly property real targetSize: switchMouse.pressed
                ? Math.min(track.height - 2, baseSize + Math.round(2 * Theme.fontScale))
                : baseSize
            readonly property real onMargin: Math.round((track.height - Math.round(20 * Theme.fontScale)) / 2)
            readonly property real offMargin: Math.round((track.height - Math.round(14 * Theme.fontScale)) / 2)

            width: targetSize
            height: targetSize
            radius: height / 2
            anchors.verticalCenter: parent.verticalCenter
            x: root.checked ? (track.width - width - onMargin) : offMargin
            color: root.checked ? Theme.badgeFg : Theme.textDim

            Behavior on width { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing } }
            Behavior on height { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing } }
            Behavior on x { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing } }
            Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
        }
    }

    MouseArea {
        id: switchMouse
        anchors.fill: parent
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled(!root.checked)
    }
}
