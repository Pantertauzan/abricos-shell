import QtQuick
import "../services"

// Borderless tonal circular icon button matching Android 16 / M3 Expressive style,
// with optional spin animation for scan / refresh actions.
Rectangle {
    id: root

    property string icon: ""
    property bool active: false
    property bool spinning: false
    property real size: Math.round(28 * Theme.fontScale)
    property real iconSize: Math.round(14 * Theme.fontScale)
    property color fg: Theme.text
    property color dimFg: Theme.textDim
    property color ringColor: "transparent"
    property color hoverFill: Theme.surfaceHover

    signal clicked()

    implicitWidth: root.size
    implicitHeight: root.size
    radius: implicitHeight / 2
    color: root.active ? Theme.badgeFill
         : mouse.containsMouse && root.enabled ? root.hoverFill : Theme.surface
    border.width: 0
    opacity: root.enabled ? 1.0 : 0.45
    scale: mouse.pressed && root.enabled ? 0.92 : 1.0

    Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
    Behavior on scale { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing } }

    ThemedIcon {
        id: glyph
        anchors.centerIn: parent
        name: root.icon
        size: root.iconSize
        color: root.active ? Theme.badgeFg
             : mouse.containsMouse && root.enabled ? root.fg : root.dimFg

        RotationAnimation on rotation {
            running: root.visible && root.spinning && Theme.animEnabled
            from: 0
            to: 360
            duration: Theme.durSlow * 3
            loops: Animation.Infinite
            onRunningChanged: if (!running) glyph.rotation = 0
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}
