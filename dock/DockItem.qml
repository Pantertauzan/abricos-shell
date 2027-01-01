import QtQuick
import "../services"
import "../components"

// Single frameless dock app icon with crisp hover lift, running indicator dot/pill, and floating tooltip.
// Click focuses an existing window (switching to its workspace); Ctrl+Click launches a new instance.
Item {
    id: root

    property var entry: null
    property int tileSize: 48
    property bool windowVisible: true

    readonly property string ico: AppService.iconSource(entry)
    readonly property string appName: String(entry?.name ?? "")
    readonly property int runningCount: DockService.runningCount(root.entry)
    readonly property bool isFocused: DockService.isFocused(root.entry)

    implicitWidth: tileSize
    implicitHeight: tileSize

    // Floating tooltip pill above icon (or below when bar is at bottom and dock sits at top)
    Rectangle {
        visible: area.containsMouse && root.appName !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: Theme.barAtBottom ? parent.bottom : undefined
        anchors.topMargin: Theme.barAtBottom ? Math.round(14 * Theme.fontScale) : 0
        anchors.bottom: Theme.barAtBottom ? undefined : parent.top
        anchors.bottomMargin: Theme.barAtBottom ? 0 : Math.round(14 * Theme.fontScale)
        implicitWidth: tipLbl.implicitWidth + Math.round(14 * Theme.fontScale)
        implicitHeight: Math.round(22 * Theme.fontScale)
        radius: Math.round(implicitHeight / 2)
        color: Theme.drawerBg
        border.width: 1
        border.color: Theme.border
        z: 10

        StyledText {
            id: tipLbl
            anchors.centerIn: parent
            text: root.appName
            font.pixelSize: Theme.menuFontSizeSmall
            color: Theme.text
        }
    }

    Item {
        id: tileBg
        anchors.fill: parent
        scale: area.pressed ? 0.90 : (area.containsMouse ? 1.10 : 1.0)
        transform: Translate { y: area.containsMouse ? (Theme.barAtBottom ? Math.round(5 * Theme.fontScale) : -Math.round(5 * Theme.fontScale)) : 0 }

        Behavior on scale { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutBack } }

        // Subtle translucent hover/press halo without any opaque white box
        Rectangle {
            anchors.fill: parent
            radius: Math.max(10, Math.round(root.tileSize * 0.24))
            color: area.pressed ? Qt.alpha(Theme.text, 0.18)
                 : area.containsMouse ? Qt.alpha(Theme.text, 0.10) : "transparent"
            Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
        }

        Image {
            id: iconImg
            anchors.centerIn: parent
            width: Math.round(root.tileSize * 0.86)
            height: width
            visible: root.windowVisible && root.ico !== "" && status === Image.Ready
            source: root.windowVisible ? root.ico : ""
            sourceSize: Qt.size(Math.max(1, width * 2), Math.max(1, height * 2))
            fillMode: Image.PreserveAspectFit
            smooth: true
            asynchronous: true
        }

        ThemedIcon {
            anchors.centerIn: parent
            visible: !iconImg.visible
            name: "apps"
            size: Math.round(root.tileSize * 0.64)
            color: Theme.text
        }
    }

    // Running window indicator dot/pill along the outer screen edge of the dock pill
    Rectangle {
        visible: root.runningCount > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: Theme.barAtBottom ? parent.top : undefined
        anchors.topMargin: Theme.barAtBottom ? -Math.round(5 * Theme.fontScale) : 0
        anchors.bottom: Theme.barAtBottom ? undefined : parent.bottom
        anchors.bottomMargin: Theme.barAtBottom ? 0 : -Math.round(5 * Theme.fontScale)
        width: root.isFocused ? Math.round(14 * Theme.fontScale) : Math.round(5 * Theme.fontScale)
        height: Math.round(3 * Theme.fontScale)
        radius: height / 2
        color: root.isFocused ? Theme.accent : Qt.alpha(Theme.text, 0.65)
        Behavior on width { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing } }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            const forceNew = (mouse.modifiers & Qt.ControlModifier) !== 0;
            DockService.activateOrLaunch(root.entry, forceNew, !forceNew);
        }
    }
}
