import QtQuick
import "../services"

// Controlled on/off switch: bind `checked`, update your source in `onToggled`.
Item {
    id: root

    property bool checked: false
    signal toggled(bool checked)

    implicitWidth: Math.round(40 * Theme.fontScale)
    implicitHeight: Math.round(22 * Theme.fontScale)
    opacity: enabled ? 1.0 : 0.4

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? Theme.badgeFill : Theme.surfaceHover
        border.width: 1
        border.color: root.checked ? Theme.badgeFill : Theme.border

        Behavior on color {
            enabled: Theme.animEnabled
            ColorAnimation { duration: Theme.durFast }
        }

        Rectangle {
            readonly property real inset: 3
            width: parent.height - inset * 2
            height: width
            radius: width / 2
            y: inset
            x: root.checked ? parent.width - width - inset : inset
            color: root.checked ? Theme.badgeFg : Theme.text
            scale: switchMouse.pressed ? 0.88 : 1.0

            Behavior on x {
                enabled: Theme.animEnabled
                NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing }
            }
            Behavior on color {
                enabled: Theme.animEnabled
                ColorAnimation { duration: Theme.durFast }
            }
            Behavior on scale {
                enabled: Theme.animEnabled
                NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing }
            }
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
