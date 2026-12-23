import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Output / Input header row with a clickable device selector pill right next to the title.
// Clicking the device pill expands an inline list of available sinks/sources to switch between.
ColumnLayout {
    id: root

    property string icon: ""
    property string title: ""
    property string device: ""
    property var devices: []            // [{ id, name, active }]
    property bool selectable: true
    property bool expanded: false

    signal toggleExpanded()
    signal devicePicked(string deviceId)

    Layout.fillWidth: true
    spacing: Math.round(Theme.menuSpacing * 0.5)

    RowLayout {
        Layout.fillWidth: true
        spacing: Math.round(Theme.menuSpacing * 0.6)

        ThemedIcon {
            name: root.icon
            color: Theme.text
            size: Theme.menuIconSize
        }

        StyledText {
            text: root.title
            font.weight: Font.Bold
        }

        // Clickable device name pill (expands the inline device picker).
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.round(Theme.menuRowHeight * 0.78)
            radius: Theme.badgeRadius
            color: !root.selectable ? "transparent"
                 : root.expanded ? Theme.surfaceHover
                 : pillMouse.containsMouse ? Theme.surfaceHover : Theme.surface

            Behavior on color {
                enabled: Theme.animEnabled
                ColorAnimation { duration: Theme.durFast }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.round(Theme.menuSpacing * 0.7)
                anchors.rightMargin: Math.round(Theme.menuSpacing * 0.5)
                spacing: 4

                StyledText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignRight
                    text: root.device
                    dim: !root.expanded && !pillMouse.containsMouse
                    elide: Text.ElideRight
                    font.pixelSize: Theme.menuFontSizeSmall
                }

                ThemedIcon {
                    visible: root.selectable
                    name: "chevron-right"
                    size: Math.round(Theme.menuIconSize * 0.68)
                    color: root.expanded || pillMouse.containsMouse ? Theme.accent : Theme.textDim
                    rotation: root.expanded ? -90 : 90

                    Behavior on rotation {
                        enabled: Theme.animEnabled
                        NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing }
                    }
                }
            }

            MouseArea {
                id: pillMouse
                anchors.fill: parent
                enabled: root.selectable
                hoverEnabled: true
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.toggleExpanded()
            }
        }
    }

    // Inline device list shown when the pill is expanded.
    ColumnLayout {
        visible: root.expanded && root.selectable
        Layout.fillWidth: true
        spacing: Math.round(Theme.menuSpacing * 0.35)

        ListView {
            id: devList
            visible: (root.devices ?? []).length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, Math.round(140 * Theme.fontScale))
            clip: true
            spacing: Math.round(Theme.menuSpacing * 0.35)
            boundsBehavior: Flickable.StopAtBounds
            model: root.expanded ? (root.devices ?? []) : []

            delegate: MenuButton {
                required property var modelData

                width: devList.width
                icon: modelData.active ? "check" : root.icon
                text: modelData.name
                highlighted: modelData.active
                onClicked: root.devicePicked(modelData.id)
            }
        }

        StyledText {
            visible: (root.devices ?? []).length === 0
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            dim: true
            font.pixelSize: Theme.menuFontSizeSmall
            text: "No devices found"
        }
    }
}
