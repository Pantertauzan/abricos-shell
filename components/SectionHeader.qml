import QtQuick
import QtQuick.Layouts
import "../services"

// Clean M3 Expressive / NothingOS section caption with optional accent dot and divider line,
// plus a `trailing` slot for inline controls such as a circular refresh button.
RowLayout {
    id: root

    property string text: ""
    property bool showLine: false
    property bool showDot: false
    property alias trailing: trailingBox.data

    Layout.fillWidth: true
    spacing: Math.round(8 * Theme.fontScale)

    Rectangle {
        visible: root.showDot
        implicitWidth: Math.round(6 * Theme.fontScale)
        implicitHeight: implicitWidth
        radius: implicitWidth / 2
        color: Theme.badgeFill
    }

    StyledText {
        text: root.text.toUpperCase()
        font.pixelSize: Theme.menuFontSizeSmall
        font.weight: Font.Bold
        font.letterSpacing: 0.6
        color: Theme.textDim
        Layout.fillWidth: !root.showLine
        elide: Text.ElideRight
    }

    Rectangle {
        visible: root.showLine
        Layout.fillWidth: true
        implicitHeight: 1
        color: Qt.alpha(Theme.text, 0.10)
    }

    RowLayout {
        id: trailingBox
        visible: children.length > 0
        spacing: Math.round(4 * Theme.fontScale)
    }
}
