import QtQuick
import QtQuick.Layouts
import "../services"

// Segmented tab selector with a sliding active pill. `model` is a list of labels;
// `currentIndex` is controlled.
Rectangle {
    id: root

    property var model: []
    property int currentIndex: 0
    signal selected(int index)

    readonly property Item currentItem: root.currentIndex >= 0 && root.currentIndex < rep.count
                                        ? rep.itemAt(root.currentIndex) : null

    implicitHeight: Math.round(30 * Theme.fontScale)
    Layout.fillWidth: true
    radius: Theme.badgeRadius
    color: Theme.surface

    property bool _ready: false
    Component.onCompleted: Qt.callLater(() => { if (root) root._ready = true; })

    Rectangle {
        visible: root.currentItem !== null && root.currentItem.width > 0
        x: (root.currentItem ? root.currentItem.x : 0) + row.anchors.margins
        y: row.anchors.margins
        width: root.currentItem ? root.currentItem.width : 0
        height: root.height - row.anchors.margins * 2
        radius: Math.max(2, Theme.badgeRadius - 2)
        color: Theme.badgeFill

        Behavior on x { enabled: root._ready && Theme.animEnabled; NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing } }
        Behavior on width { enabled: root._ready && Theme.animEnabled; NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing } }
        Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
    }

    RowLayout {
        id: row
        anchors.fill: parent
        anchors.margins: 3
        spacing: 3

        Repeater {
            id: rep
            model: root.model

            delegate: Rectangle {
                id: tab
                required property var modelData
                required property int index
                readonly property bool current: index === root.currentIndex

                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Math.max(2, Theme.badgeRadius - 2)
                color: !current && tabMouse.containsMouse ? Theme.surfaceHover : "transparent"

                Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }

                StyledText {
                    anchors.centerIn: parent
                    width: Math.max(0, Math.min(implicitWidth, parent.width - 4))
                    horizontalAlignment: Text.AlignHCenter
                    text: tab.modelData
                    color: tab.current ? Theme.badgeFg : Theme.textDim
                    font.pixelSize: Theme.menuFontSizeSmall
                    font.weight: Font.Bold

                    Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
                }

                MouseArea {
                    id: tabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selected(tab.index)
                }
            }
        }
    }
}
