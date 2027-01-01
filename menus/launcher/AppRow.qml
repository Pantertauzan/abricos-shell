import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// One launcher result: app icon (or the pack's "apps" glyph), name, dim generic name.
Rectangle {
    id: root

    property var entry: null
    property bool selected: false
    signal activated()
    signal hovered()

    readonly property string iconSource: AppService.iconSource(root.entry)

    implicitHeight: Math.round(Theme.menuRowHeight * 1.15)
    radius: Math.min(Math.round(height / 2), Math.max(14, Theme.menuRadius))
    color: root.selected ? Theme.surfaceHover : "transparent"

    Behavior on color {
        enabled: Theme.animEnabled
        ColorAnimation { duration: Theme.durFast }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Math.round(Theme.menuSpacing * 0.8)
        anchors.rightMargin: Math.round(Theme.menuSpacing * 0.8)
        spacing: Theme.menuSpacing

        Item {
            id: iconBox
            implicitWidth: Math.round(Theme.menuIconSize * 1.4)
            implicitHeight: implicitWidth

            Image {
                id: appIcon
                anchors.fill: parent
                visible: root.iconSource !== "" && status === Image.Ready
                source: root.iconSource
                sourceSize.width: iconBox.implicitWidth * 2
                sourceSize.height: iconBox.implicitHeight * 2
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false
                smooth: true
            }
            ThemedIcon {
                anchors.centerIn: parent
                visible: !appIcon.visible
                name: "apps"
                color: Theme.textDim
                size: Theme.menuIconSize
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: root.entry?.name ?? ""
                elide: Text.ElideRight
                font.weight: Theme.fontWeight
            }
            StyledText {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.entry?.genericName || root.entry?.comment || ""
                dim: true
                elide: Text.ElideRight
                font.pixelSize: Theme.menuFontSizeSmall
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPositionChanged: root.hovered()
        onClicked: root.activated()
    }
}
