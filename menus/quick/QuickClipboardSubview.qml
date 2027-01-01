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
    spacing: Theme.joinedGap

    MenuBanner {
        groupPos: "top"
        icon: "clipboard"
        title: "Clipboard"
        subtitle: ClipboardService.count + " in RAM · " + ClipboardService.formatBytes(ClipboardService.totalBytes)
        trailing: [
            Rectangle {
                visible: ClipboardService.count > 0
                implicitWidth: clearLbl.implicitWidth + Math.round(14 * Theme.fontScale)
                implicitHeight: Math.round(28 * Theme.fontScale)
                radius: implicitHeight / 2
                color: clearArea.containsMouse ? Theme.urgent : Qt.alpha(Theme.badgeFg, 0.16)

                StyledText {
                    id: clearLbl
                    anchors.centerIn: parent
                    text: "Clear"
                    font.pixelSize: Theme.menuFontSizeSmall
                    font.weight: Font.Bold
                    color: clearArea.containsMouse ? Theme.contrastOn(Theme.urgent) : Theme.badgeFg
                }

                MouseArea {
                    id: clearArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ClipboardService.clear()
                }
            },
            Rectangle {
                implicitWidth: Math.round(28 * Theme.fontScale)
                implicitHeight: implicitWidth
                radius: implicitHeight / 2
                color: backArea.containsMouse ? Qt.alpha(Theme.badgeFg, 0.28) : Qt.alpha(Theme.badgeFg, 0.16)

                ThemedIcon {
                    anchors.centerIn: parent
                    name: "chevron-left"
                    size: Math.round(14 * Theme.fontScale)
                    color: Theme.badgeFg
                }

                MouseArea {
                    id: backArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.back()
                }
            }
        ]
    }

    MenuCard {
        groupPos: "bottom"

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
