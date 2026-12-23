import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../../services"
import "../../components"

// One clipboard history item: either a 2-line text preview or a rounded image thumbnail,
// metadata caption (size / format / lines), and a delete button.
Rectangle {
    id: root

    property var entry: null
    property bool selected: false
    property bool active: true          // false when menu is closed so thumbnails release textures
    signal activated()
    signal hovered()
    signal removed()

    readonly property bool isImage: root.entry?.kind === "image"
    readonly property real thumbW: Math.round(76 * Theme.fontScale)
    readonly property real thumbH: Math.round(48 * Theme.fontScale)
    readonly property string meta: {
        if (!root.entry)
            return "";
        const size = ClipboardService.formatBytes(root.entry.bytes);
        if (root.isImage) {
            const fmt = String(root.entry.mime || "image").replace(/^image\//, "").toUpperCase();
            return fmt + " · " + size;
        }
        const n = root.entry.lines ?? 1;
        return (n > 1 ? n + " lines · " : "") + size;
    }

    implicitHeight: root.isImage ? Math.round(62 * Theme.fontScale) : Math.round(52 * Theme.fontScale)
    radius: Theme.badgeRadius
    color: root.selected ? Theme.surfaceHover : Theme.surface
    border.width: 1
    border.color: root.selected ? Theme.accent : Theme.cardBorder

    Behavior on color {
        enabled: Theme.animEnabled
        ColorAnimation { duration: Theme.durFast }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPositionChanged: root.hovered()
        onClicked: root.activated()
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Math.round(Theme.menuSpacing * 0.8)
        anchors.rightMargin: Math.round(Theme.menuSpacing * 0.6)
        spacing: Theme.menuSpacing

        // Image thumbnail (decoded only at thumbnail size while the menu is visible).
        ClippingRectangle {
            visible: root.isImage
            implicitWidth: root.thumbW
            implicitHeight: root.thumbH
            Layout.preferredWidth: root.thumbW
            Layout.preferredHeight: root.thumbH
            Layout.alignment: Qt.AlignVCenter
            radius: Math.max(3, Math.round(Theme.badgeRadius / 2))
            color: Theme.islandBg
            antialiasing: true

            ThemedIcon {
                anchors.centerIn: parent
                visible: thumbImg.status !== Image.Ready
                name: "camera"
                size: Math.round(Theme.menuIconSize * 1.1)
                color: Theme.textDim
            }

            Image {
                id: thumbImg
                anchors.fill: parent
                visible: status === Image.Ready
                source: root.active && root.isImage && root.entry?.path
                    ? "file://" + encodeURI(root.entry.path).replace(/#/g, "%23").replace(/\?/g, "%3F")
                    : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                smooth: true
                sourceSize: Qt.size(Math.round(root.thumbW * 2), Math.round(root.thumbH * 2))
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 2

            StyledText {
                Layout.fillWidth: true
                text: root.isImage ? "Image" : (root.entry?.preview ?? "")
                font.weight: Theme.fontWeight
                wrapMode: root.isImage ? Text.NoWrap : Text.WrapAnywhere
                maximumLineCount: root.isImage ? 1 : 2
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                text: root.meta
                dim: true
                font.pixelSize: Theme.menuFontSizeSmall
            }
        }

        // Delete single item from RAM history.
        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Math.round(Theme.menuIconSize * 1.25)
            implicitHeight: implicitWidth
            radius: Theme.badgeRadius
            color: delMouse.containsMouse ? Qt.alpha(Theme.urgent, 0.2) : "transparent"

            Behavior on color {
                enabled: Theme.animEnabled
                ColorAnimation { duration: Theme.durFast }
            }

            ThemedIcon {
                anchors.centerIn: parent
                name: "close"
                size: Math.round(Theme.menuIconSize * 0.72)
                color: delMouse.containsMouse ? Theme.urgent : Theme.textDim
            }

            MouseArea {
                id: delMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.removed()
            }
        }
    }
}
