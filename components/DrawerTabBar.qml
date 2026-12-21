import QtQuick
import QtQuick.Layouts
import "../services"

// Image-4-inspired top horizontal icon+label navigation strip with sliding active underline indicator.
// Shared between StartMenu and BarSettingsMenu for consistent tab-switching UX.
Item {
    id: root

    // Array of { id, label, icon, badgeDot? }
    property var model: []
    property string activeTab: ""
    property bool compact: false
    property string trailingIcon: ""
    property bool trailingDanger: false

    signal tabSelected(string id)
    signal trailingClicked()

    property bool _ready: false
    readonly property int tabHeight: Math.round((compact ? 46 : 52) * Theme.fontScale)
    readonly property int activeIndex: {
        for (let i = 0; i < model.length; i++)
            if (model[i]?.id === activeTab) return i;
        return -1;
    }
    readonly property Item activeItem: activeIndex >= 0 && activeIndex < rep.count ? rep.itemAt(activeIndex) : null

    Layout.fillWidth: true
    implicitHeight: tabHeight

    Component.onCompleted: Qt.callLater(() => { if (root) root._ready = true; })

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: Math.round(2 * Theme.fontScale)

        Item {
            id: tabStrip
            Layout.fillWidth: true
            Layout.fillHeight: true

            RowLayout {
                anchors.fill: parent
                spacing: 0

                Repeater {
                    id: rep
                    model: root.model

                    delegate: Item {
                        id: tabBtn
                        required property var modelData
                        readonly property bool selected: root.activeTab === modelData.id

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 3
                            radius: Math.max(6, Theme.badgeRadius - 2)
                            color: !tabBtn.selected && tabArea.containsMouse ? Theme.surfaceHover : "transparent"
                            opacity: 0.55
                            Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
                        }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: Math.round(3 * Theme.fontScale)

                            Item {
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: Math.round((root.compact ? 17 : 19) * Theme.fontScale)
                                implicitHeight: implicitWidth

                                ThemedIcon {
                                    anchors.fill: parent
                                    name: tabBtn.modelData.icon ?? ""
                                    size: parent.implicitWidth
                                    color: tabBtn.selected ? Theme.accent : (tabArea.containsMouse ? Theme.text : Theme.textDim)
                                }

                                Rectangle {
                                    visible: !!tabBtn.modelData.badgeDot && !tabBtn.selected
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.topMargin: -2
                                    anchors.rightMargin: -3
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: Theme.badgeFill
                                }
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                text: tabBtn.modelData.label ?? ""
                                font.pixelSize: Math.round((root.compact ? 10 : 11) * Theme.fontScale)
                                font.weight: tabBtn.selected ? Font.Bold : Font.Medium
                                color: tabBtn.selected ? Theme.accent : (tabArea.containsMouse ? Theme.text : Theme.textDim)
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: tabArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.tabSelected(tabBtn.modelData.id)
                        }
                    }
                }
            }

            // Sliding active underline bar sitting flush on the bottom hairline
            Rectangle {
                id: indicator
                z: 2
                visible: root.activeItem !== null && root.activeItem.width > 0
                anchors.bottom: parent.bottom
                height: Math.max(2, Math.round(3 * Theme.fontScale))
                radius: height / 2
                color: Theme.accent
                width: root.activeItem ? Math.max(24, Math.round(root.activeItem.width * 0.62)) : 0
                x: root.activeItem ? Math.round(root.activeItem.x + (root.activeItem.width - width) / 2) : 0

                Behavior on x {
                    enabled: root._ready && Theme.animEnabled
                    NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing }
                }
                Behavior on width {
                    enabled: root._ready && Theme.animEnabled
                    NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing }
                }
            }
        }

        // Optional trailing action (e.g., Power icon on the right side of Start Menu tab bar)
        Rectangle {
            visible: root.trailingIcon !== ""
            Layout.alignment: Qt.AlignVCenter
            Layout.leftMargin: Math.round(6 * Theme.fontScale)
            implicitWidth: Math.round(34 * Theme.fontScale)
            implicitHeight: implicitWidth
            radius: Theme.badgeRadius
            color: trailArea.containsMouse ? (root.trailingDanger ? Theme.urgent : Theme.surfaceHover) : Theme.surface
            scale: trailArea.pressed ? 0.9 : 1.0

            Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
            Behavior on scale { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing } }

            ThemedIcon {
                anchors.centerIn: parent
                name: root.trailingIcon
                size: Math.round(17 * Theme.fontScale)
                color: trailArea.containsMouse && root.trailingDanger ? Theme.contrastOn(Theme.urgent) : Theme.text
            }

            MouseArea {
                id: trailArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.trailingClicked()
            }
        }
    }

    // Bottom divider hairline spanning full width
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: Theme.border
        opacity: 0.7
    }
}
