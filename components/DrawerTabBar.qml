import QtQuick
import QtQuick.Layouts
import "../services"

// Clean Material 3 primary navigation tab bar: icon stacked over label with accent-tinted
// active text/icon and a smooth sliding underline matching the active label width.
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
    property int _hoveredIndex: -1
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
    onActiveTabChanged: root._hoveredIndex = -1

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: Math.round(8 * Theme.fontScale)

        Item {
            id: tabStrip
            Layout.fillWidth: true
            Layout.fillHeight: true

            RowLayout {
                id: innerRow
                anchors.fill: parent
                spacing: 0

                Repeater {
                    id: rep
                    model: root.model

                    delegate: Item {
                        id: tabBtn
                        required property var modelData
                        required property int index
                        readonly property bool selected: root.activeTab === modelData.id
                        readonly property real labelWidth: tabLabel.implicitWidth

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true

                        ColumnLayout {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: -Math.round(2 * Theme.fontScale)
                            spacing: Math.round(4 * Theme.fontScale)

                            Item {
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: Math.round((root.compact ? 17 : 19) * Theme.fontScale)
                                implicitHeight: implicitWidth

                                ThemedIcon {
                                    anchors.fill: parent
                                    name: tabBtn.modelData.icon ?? ""
                                    size: parent.implicitWidth
                                    color: tabBtn.selected ? Theme.accent
                                         : (root._hoveredIndex === tabBtn.index ? Theme.text : Theme.textDim)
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
                                id: tabLabel
                                Layout.alignment: Qt.AlignHCenter
                                text: tabBtn.modelData.label ?? ""
                                font.pixelSize: Math.round((root.compact ? 11 : 12) * Theme.fontScale)
                                font.weight: Font.Bold
                                color: tabBtn.selected ? Theme.accent
                                     : (root._hoveredIndex === tabBtn.index ? Theme.text : Theme.textDim)
                                elide: Text.ElideRight

                                Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
                            }
                        }

                        MouseArea {
                            id: tabArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root._hoveredIndex = tabBtn.index
                            onExited: if (root._hoveredIndex === tabBtn.index) root._hoveredIndex = -1
                            onClicked: {
                                root._hoveredIndex = -1;
                                root.tabSelected(tabBtn.modelData.id);
                            }
                        }
                    }
                }
            }

            // Sliding underline directly beneath the active tab's text.
            // targetX uses targetW (never the animated `width`) so x's Behavior never restarts per-frame.
            Rectangle {
                id: indicator
                readonly property real targetW: root.activeItem
                    ? Math.max(24, Math.min(root.activeItem.width - 12, Math.round(root.activeItem.labelWidth + 4)))
                    : 0
                readonly property real targetX: root.activeItem
                    ? Math.round(root.activeItem.x + (root.activeItem.width - targetW) / 2)
                    : 0

                z: 2
                visible: root.activeItem !== null && root.activeItem.width > 0
                anchors.bottom: parent.bottom
                height: Math.max(2, Math.round(3 * Theme.fontScale))
                radius: height / 2
                color: Theme.accent
                width: targetW
                x: targetX

                Behavior on x {
                    enabled: root._ready && Theme.animEnabled
                    NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing }
                }
                Behavior on width {
                    enabled: root._ready && Theme.animEnabled
                    NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing }
                }
                Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
            }
        }

        // Optional trailing circular action (e.g., Power icon on the right side of Start Menu tab bar)
        Rectangle {
            visible: root.trailingIcon !== ""
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Math.round(36 * Theme.fontScale)
            implicitHeight: implicitWidth
            radius: implicitHeight / 2
            color: trailArea.containsMouse ? (root.trailingDanger ? Theme.urgent : Theme.surfaceHover) : Theme.cardBg
            scale: trailArea.pressed ? 0.92 : 1.0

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
}
