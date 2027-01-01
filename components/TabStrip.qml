import QtQuick
import QtQuick.Layouts
import "../services"

// Full-pill M3 Expressive segmented tab selector with a sliding active pill indicator.
// Hover pill is layered strictly below the sliding active pill (z: 0 < z: 1 < z: 2)
// so clicking an option never leaves a ghost/shadow overlap.
Rectangle {
    id: root

    property var model: []
    property int currentIndex: 0
    signal selected(int index)

    property bool _ready: false
    property int _hoveredIndex: -1
    readonly property Item currentItem: root.currentIndex >= 0 && root.currentIndex < rep.count
                                        ? rep.itemAt(root.currentIndex) : null
    readonly property Item hoveredItem: root._hoveredIndex >= 0 && root._hoveredIndex < rep.count && root._hoveredIndex !== root.currentIndex
                                        ? rep.itemAt(root._hoveredIndex) : null

    implicitHeight: Math.round(34 * Theme.fontScale)
    Layout.fillWidth: true
    radius: implicitHeight / 2
    color: Theme.surface

    Component.onCompleted: Qt.callLater(() => { if (root) root._ready = true; })
    onCurrentIndexChanged: root._hoveredIndex = -1

    // Hover pill strictly behind the sliding active pill
    Rectangle {
        z: 0
        visible: root.hoveredItem !== null && root.hoveredItem.width > 0
        x: (root.hoveredItem ? root.hoveredItem.x : 0) + row.anchors.margins
        y: row.anchors.margins
        width: root.hoveredItem ? root.hoveredItem.width : 0
        height: root.height - row.anchors.margins * 2
        radius: height / 2
        color: Theme.surfaceHover
    }

    Rectangle {
        z: 1
        visible: root.currentItem !== null && root.currentItem.width > 0
        x: (root.currentItem ? root.currentItem.x : 0) + row.anchors.margins
        y: row.anchors.margins
        width: root.currentItem ? root.currentItem.width : 0
        height: root.height - row.anchors.margins * 2
        radius: height / 2
        color: Theme.badgeFill

        Behavior on x { enabled: root._ready && Theme.animEnabled; NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing } }
        Behavior on width { enabled: root._ready && Theme.animEnabled; NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing } }
        Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
    }

    RowLayout {
        id: row
        z: 2
        anchors.fill: parent
        anchors.margins: 3
        spacing: 3

        Repeater {
            id: rep
            model: root.model

            delegate: Item {
                id: tab
                required property var modelData
                required property int index
                readonly property bool current: index === root.currentIndex

                Layout.fillWidth: true
                Layout.fillHeight: true

                StyledText {
                    anchors.centerIn: parent
                    width: Math.max(0, Math.min(implicitWidth, parent.width - 8))
                    horizontalAlignment: Text.AlignHCenter
                    text: tab.modelData
                    color: tab.current ? Theme.badgeFg : Theme.textDim
                    font.pixelSize: Theme.menuFontSizeSmall
                    font.weight: Font.Bold
                    elide: Text.ElideRight

                    Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
                }

                MouseArea {
                    id: tabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root._hoveredIndex = tab.index
                    onExited: if (root._hoveredIndex === tab.index) root._hoveredIndex = -1
                    onClicked: {
                        root._hoveredIndex = -1;
                        root.selected(tab.index);
                    }
                }
            }
        }
    }
}
