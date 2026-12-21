import QtQuick
import "../../services"

// Single workspace dot inside WorkspaceDots recessed capsule pill.
Item {
    id: root

    property var tag: null
    property real slotSize: 10
    property bool isPrimaryActive: false
    property real ballProximity: 0
    signal activated()

    readonly property bool exists: !!tag?.exists
    readonly property bool occupied: !!tag?.occupied
    readonly property bool urgent: !!tag?.urgent
    readonly property real dotSize: Math.max(6, Math.round(slotSize * (root.occupied || root.isPrimaryActive ? 0.88 : 0.68)))

    implicitWidth: slotSize
    implicitHeight: Theme.badgeHeight
    opacity: root.exists ? 1.0 : 0.25

    Rectangle {
        anchors.centerIn: parent
        width: root.dotSize
        height: root.dotSize
        radius: Math.min(width, height) / 2 * Theme.tagRoundness
        color: root.urgent ? Theme.urgent
             : root.isPrimaryActive ? Theme.workspaceActive
             : root.occupied ? Theme.tagOccupied
             : Theme.tagEmpty
        scale: mouse.pressed ? 0.8 : (mouse.containsMouse ? 1.25 : (1.0 + 0.1 * root.ballProximity))

        Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
        Behavior on scale { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing } }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: root.exists
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }
}
