import QtQuick
import QtQuick.Layouts
import "../services"

// Hero banner header card used inside centered/anchored overlay panels
// (PowerOverlay, LauncherMenu, ClipboardMenu, TrayMenu).
MenuCard {
    id: root

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property string valueText: ""
    property bool uppercase: true
    property color fg: Theme.badgeFg
    property bool showMedallion: true
    property bool customLeading: false
    property bool compact: false
    property alias leading: leadingSlot.data
    property alias trailing: trailingSlot.data

    fill: Theme.badgeFill
    showBorder: false
    groupPos: ""
    topLeftRadius: root.cardRadius
    topRightRadius: root.cardRadius
    bottomLeftRadius: root.cardRadius
    bottomRightRadius: root.cardRadius
    pad: Math.max(4, Math.round(Theme.menuPadding * 0.9) - (root.compact ? Math.round(1 * Theme.fontScale) : 0))

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.menuSpacing

        Rectangle {
            visible: root.showMedallion
            implicitWidth: Math.round((root.compact ? 36 : 38) * Theme.fontScale)
            implicitHeight: implicitWidth
            radius: implicitHeight / 2
            color: Qt.alpha(root.fg, 0.14)

            ThemedIcon {
                anchors.centerIn: parent
                visible: root.icon !== "" && !root.customLeading
                name: root.icon
                size: Math.round((root.compact ? 19 : 20) * Theme.fontScale)
                color: root.fg
            }

            Item {
                id: leadingSlot
                anchors.centerIn: parent
                width: Math.round((root.compact ? 20 : 22) * Theme.fontScale)
                height: width
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 1

            StyledText {
                Layout.fillWidth: true
                text: root.uppercase ? root.title.toUpperCase() : root.title
                color: root.fg
                font.pixelSize: Theme.menuFontSizeLarge
                font.weight: Font.Bold
                elide: Text.ElideRight
            }

            StyledText {
                visible: root.subtitle !== ""
                Layout.fillWidth: true
                text: root.subtitle
                color: Qt.alpha(root.fg, 0.74)
                font.pixelSize: Theme.menuFontSizeSmall
                elide: Text.ElideRight
            }
        }

        StyledText {
            visible: root.valueText !== ""
            Layout.alignment: Qt.AlignVCenter
            text: root.valueText
            color: root.fg
            font.pixelSize: Theme.menuFontSizeLarge
            font.weight: Font.Bold
        }

        RowLayout {
            id: trailingSlot
            visible: children.length > 0
            Layout.alignment: Qt.AlignVCenter
            spacing: Math.round(6 * Theme.fontScale)
        }
    }
}
