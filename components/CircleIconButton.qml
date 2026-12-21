import QtQuick
import "../services"

// Circular outlined icon button matching CalendarMenu / WeatherCard controls,
// with optional spin animation for scan / refresh actions.
Rectangle {
    id: root

    property string icon: ""
    property bool active: false
    property bool spinning: false
    property real size: Math.round(26 * Theme.fontScale)
    property real iconSize: Math.round(14 * Theme.fontScale)
    property color fg: Theme.text
    property color dimFg: Theme.textDim
    property color ringColor: Theme.border
    property color hoverFill: Theme.surfaceHover

    signal clicked()

    implicitWidth: root.size
    implicitHeight: root.size
    radius: implicitHeight / 2
    color: root.active ? Theme.accent
         : mouse.containsMouse && root.enabled ? root.hoverFill : "transparent"
    border.width: 1
    border.color: root.active ? Theme.accent : root.ringColor
    opacity: root.enabled ? 1.0 : 0.45

    Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }

    ThemedIcon {
        id: glyph
        anchors.centerIn: parent
        name: root.icon
        size: root.iconSize
        color: root.active ? Theme.contrastOn(Theme.accent)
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
