import QtQuick
import QtQuick.Layouts
import "../services"

// Borderless tonal pill navigation strip with a sliding full-pill active tab highlight.
// Hover highlight sits strictly below the active indicator (z: 0 < z: 1 < z: 2) so
// switching tabs never leaves a ghost/shadow overlap over the sliding pill.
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
    readonly property int tabHeight: Math.round((compact ? 42 : 46) * Theme.fontScale)
    readonly property int activeIndex: {
        for (let i = 0; i < model.length; i++)
            if (model[i]?.id === activeTab) return i;
        return -1;
    }
    readonly property Item activeItem: activeIndex >= 0 && activeIndex < rep.count ? rep.itemAt(activeIndex) : null
    readonly property Item hoveredItem: _hoveredIndex >= 0 && _hoveredIndex < rep.count && _hoveredIndex !== activeIndex
        ? rep.itemAt(_hoveredIndex) : null

    Layout.fillWidth: true
    implicitHeight: tabHeight

    Component.onCompleted: Qt.callLater(() => { if (root) root._ready = true; })
    onActiveTabChanged: root._hoveredIndex = -1

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: Math.round(6 * Theme.fontScale)

        Rectangle {
            id: tabStrip
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: height / 2
            color: Theme.cardBg

            // Hover pill strictly behind the sliding active indicator (zero ghost overlap)
            Rectangle {
                z: 0
                visible: root.hoveredItem !== null && root.hoveredItem.width > 0
                y: 4
                height: parent.height - 8
                radius: height / 2
                color: Theme.surfaceHover
                width: root.hoveredItem ? root.hoveredItem.width : 0
                x: root.hoveredItem ? (innerRow.x + root.hoveredItem.x) : 0
            }

            // Sliding tonal active pill highlight
            Rectangle {
                id: indicator
                z: 1
                visible: root.activeItem !== null && root.activeItem.width > 0
                y: 4
                height: parent.height - 8
                radius: height / 2
                color: Theme.badgeFill
                width: root.activeItem ? Math.max(0, root.activeItem.width) : 0
                x: root.activeItem ? (innerRow.x + root.activeItem.x) : 0

                Behavior on x {
                    enabled: root._ready && Theme.animEnabled
                    NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing }
                }
                Behavior on width {
                    enabled: root._ready && Theme.animEnabled
                    NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing }
                }
            }

            RowLayout {
                id: innerRow
                z: 2
                anchors.fill: parent
                anchors.margins: 4
                spacing: Math.round(2 * Theme.fontScale)

                Repeater {
                    id: rep
                    model: root.model

                    delegate: Item {
                        id: tabBtn
                        required property var modelData
                        required property int index
                        readonly property bool selected: root.activeTab === modelData.id

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: Math.round(5 * Theme.fontScale)

                            Item {
                                implicitWidth: Math.round((root.compact ? 15 : 16) * Theme.fontScale)
                                implicitHeight: implicitWidth

                                ThemedIcon {
                                    anchors.fill: parent
                                    name: tabBtn.modelData.icon ?? ""
                                    size: parent.implicitWidth
                                    color: tabBtn.selected ? Theme.badgeFg : (tabArea.containsMouse ? Theme.text : Theme.textDim)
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
                                text: tabBtn.modelData.label ?? ""
                                font.pixelSize: Math.round((root.compact ? 10.5 : 11.5) * Theme.fontScale)
                                font.weight: tabBtn.selected ? Font.Bold : Font.DemiBold
                                color: tabBtn.selected ? Theme.badgeFg : (tabArea.containsMouse ? Theme.text : Theme.textDim)
                                elide: Text.ElideRight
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
        }

        // Optional trailing circular action (e.g., Power icon on the right side of Start Menu tab bar)
        Rectangle {
            visible: root.trailingIcon !== ""
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: root.tabHeight
            implicitHeight: root.tabHeight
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
