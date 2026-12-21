import QtQuick
import QtQuick.Layouts
import "../services"

// Uppercase bold card section caption + inline hairline (matching CalendarMenu & PowerMenu),
// with an optional `trailing` slot for inline controls such as a circular refresh button.
RowLayout {
    id: root

    property string text: ""
    property bool showLine: true
    property alias trailing: trailingBox.data

    Layout.fillWidth: true
    spacing: Math.round(8 * Theme.fontScale)

    StyledText {
        text: root.text.toUpperCase()
        font.pixelSize: Theme.menuFontSizeSmall
        font.weight: Font.Bold
        Layout.fillWidth: !root.showLine
        elide: Text.ElideRight
    }

    Rectangle {
        visible: root.showLine
        Layout.fillWidth: true
        implicitHeight: 1
        color: Theme.border
    }

    RowLayout {
        id: trailingBox
        visible: children.length > 0
        spacing: Math.round(4 * Theme.fontScale)
    }
}
