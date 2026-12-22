import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"
import "../clipboard"

// Inline Clipboard history subview inside QuickSettingsMenu.
ColumnLayout {
    id: root
    property bool active: true
    signal back()
    signal done()
    spacing: Theme.menuSpacing

    RowLayout {
        Layout.fillWidth: true
        spacing: Math.round(6 * Theme.fontScale)

        CircleIconButton { icon: "chevron-left"; onClicked: root.back() }
        StyledText { Layout.fillWidth: true; text: "Clipboard History"; font.weight: Font.Bold }
        MenuButton {
            visible: ClipboardService.count > 0
            text: "Clear"
            danger: true
            implicitHeight: Math.round(28 * Theme.fontScale)
            onClicked: ClipboardService.clear()
        }
    }

    MenuCard {
        StyledText {
            visible: ClipboardService.count === 0
            Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; dim: true
            text: ClipboardService.available ? "Clipboard is empty" : "Install wl-clipboard to track history"
        }

        ListView {
            id: list
            visible: ClipboardService.count > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, Math.round(240 * Theme.fontScale))
            clip: true; spacing: Math.round(4 * Theme.fontScale)
            boundsBehavior: Flickable.StopAtBounds
            model: ClipboardService.search("", "all").slice(0, 20)

            delegate: ClipboardRow {
                required property var modelData
                required property int index
                width: list.width
                entry: modelData
                selected: false
                active: root.active
                onActivated: { ClipboardService.copy(modelData); root.done(); }
                onRemoved: ClipboardService.remove(modelData)
            }
        }
    }
}
