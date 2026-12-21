import QtQuick
import "../services"
import "../components"

// Single rounded-square dock tile with crisp hover lift and floating tooltip pill above.
Item {
    id: root

    property var entry: null
    property int tileSize: 48
    property bool windowVisible: true

    readonly property string ico: AppService.iconSource(entry)
    readonly property string appName: String(entry?.name ?? "")

    implicitWidth: tileSize
    implicitHeight: tileSize

    // Floating tooltip pill above tile
    Rectangle {
        visible: area.containsMouse && root.appName !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.top
        anchors.bottomMargin: Math.round(14 * Theme.fontScale)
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

    Rectangle {
        id: tileBg
        anchors.fill: parent
        radius: Math.max(10, Math.round(root.tileSize * 0.24))
        color: area.pressed ? Theme.surfaceHover : "#FFFFFF"
        border.width: area.containsMouse ? 2 : 0
        border.color: Theme.accent
        scale: area.pressed ? 0.92 : (area.containsMouse ? 1.09 : 1.0)
        transform: Translate { y: area.containsMouse ? -Math.round(5 * Theme.fontScale) : 0 }

        Behavior on scale { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutBack } }

        Image {
            id: iconImg
            anchors.centerIn: parent
            width: Math.round(root.tileSize * 0.72)
            height: width
            visible: root.windowVisible && root.ico !== "" && status === Image.Ready
            source: root.windowVisible ? root.ico : ""
            sourceSize: Qt.size(width * 2, height * 2)
            fillMode: Image.PreserveAspectFit
            smooth: true
            asynchronous: true
        }

        ThemedIcon {
            anchors.centerIn: parent
            visible: !iconImg.visible
            name: "apps"
            size: Math.round(root.tileSize * 0.56)
            color: "#1B3B54"
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: DockService.launch(root.entry)
    }
}
