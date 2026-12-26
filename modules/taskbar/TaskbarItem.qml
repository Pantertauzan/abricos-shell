import QtQuick
import "../../services"
import "../../components"

// Single frameless app icon on the centered bar taskbar: no box or border, subtle hover/press scale,
// and a Windows-style running/focused underline on the window-facing edge of the bar.
Item {
    id: root

    required property var modelData
    required property int index

    readonly property string ico: String(root.modelData?.iconSource ?? "")
    readonly property int runningCount: Number(root.modelData?.runningCount ?? 0)
    readonly property bool isFocused: !!root.modelData?.isFocused

    implicitWidth: Math.round(Theme.badgeHeight + 6 * Theme.scale)
    implicitHeight: Theme.barHeight

    Item {
        anchors.centerIn: parent
        width: Math.round(Theme.badgeHeight * 0.86)
        height: width
        scale: area.pressed ? 0.88 : area.containsMouse ? 1.08 : 1.0

        Behavior on scale {
            enabled: Theme.animEnabled
            NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing }
        }

        Image {
            id: iconImg
            anchors.fill: parent
            visible: root.ico !== "" && status === Image.Ready
            source: root.ico
            sourceSize: Qt.size(Math.max(1, width * 2), Math.max(1, height * 2))
            fillMode: Image.PreserveAspectFit
            smooth: true
            asynchronous: true
        }

        ThemedIcon {
            anchors.centerIn: parent
            visible: !iconImg.visible
            name: "apps"
            size: Math.round(Theme.badgeHeight * 0.68)
            color: Theme.text
        }
    }

    Rectangle {
        visible: root.runningCount > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: Theme.barAtBottom ? parent.top : undefined
        anchors.topMargin: Theme.barAtBottom ? 1 : 0
        anchors.bottom: Theme.barAtBottom ? undefined : parent.bottom
        anchors.bottomMargin: Theme.barAtBottom ? 0 : 1
        height: Math.max(2, Math.round(2.5 * Theme.scale))
        width: root.isFocused ? Math.round(14 * Theme.scale) : Math.round(5 * Theme.scale)
        radius: height / 2
        color: root.isFocused ? Theme.accent : Qt.alpha(Theme.text, 0.55)

        Behavior on width {
            enabled: Theme.animEnabled
            NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing }
        }
        Behavior on color {
            enabled: Theme.animEnabled
            ColorAnimation { duration: Theme.durFast }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            const forceNew = mouse.button === Qt.MiddleButton
                          || (mouse.modifiers & Qt.ControlModifier) !== 0
                          || (mouse.modifiers & Qt.ShiftModifier) !== 0;
            if (!DockService.activateTaskbarIndex(root.index, forceNew, !forceNew) && root.modelData)
                DockService.activateOrLaunch(root.modelData, forceNew, !forceNew);
        }
    }
}
