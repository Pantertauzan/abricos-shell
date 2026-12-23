import QtQuick
import QtQuick.Layouts
import "."

// Bottom-left session selector pill with an upward scrollable session list popover.
Item {
    id: root

    property bool expanded: false
    readonly property bool interactive: GreeterAuth.sessions.length > 0 && !GreeterAuth.busy && !GreeterAuth.authenticated
    readonly property int rowH: Math.round(34 * GreeterTheme.fontScale)
    readonly property int popWidth: Math.round(230 * GreeterTheme.fontScale)
    readonly property int maxPopHeight: Math.round(300 * GreeterTheme.fontScale)
    signal picked()

    function close() {
        root.expanded = false;
    }

    onInteractiveChanged: if (!root.interactive) root.expanded = false

    implicitWidth: triggerBtn.implicitWidth
    implicitHeight: triggerBtn.implicitHeight

    // Upward floating session list popover
    Rectangle {
        visible: root.expanded && root.interactive
        anchors.left: parent.left
        anchors.bottom: triggerBtn.top
        anchors.bottomMargin: Math.round(8 * GreeterTheme.fontScale)
        width: root.popWidth
        height: Math.min(listCol.implicitHeight + Math.round(12 * GreeterTheme.fontScale), root.maxPopHeight)
        radius: Math.max(10, GreeterTheme.cardRadius)
        color: GreeterTheme.popoverBg
        border.width: 1
        border.color: GreeterTheme.border
        clip: true

        MouseArea { anchors.fill: parent }

        Flickable {
            anchors.fill: parent
            anchors.margins: Math.round(6 * GreeterTheme.fontScale)
            contentWidth: width
            contentHeight: listCol.implicitHeight
            interactive: contentHeight > height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: listCol
                width: parent.width
                spacing: Math.round(3 * GreeterTheme.fontScale)

                Repeater {
                    model: GreeterAuth.sessions

                    delegate: Rectangle {
                        id: sItem
                        required property var modelData
                        required property int index
                        readonly property bool chosen: GreeterAuth.sessionIndex === index

                        Layout.fillWidth: true
                        implicitHeight: root.rowH
                        radius: Math.max(6, Math.min(10, GreeterTheme.fieldRadius))
                        color: chosen ? GreeterTheme.badgeFill
                             : sArea.containsMouse ? GreeterTheme.pillHoverBg : "transparent"

                        Behavior on color { enabled: GreeterTheme.animEnabled; ColorAnimation { duration: 120 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(10 * GreeterTheme.fontScale)
                            anchors.rightMargin: Math.round(10 * GreeterTheme.fontScale)
                            spacing: Math.round(8 * GreeterTheme.fontScale)

                            GreeterIcon {
                                name: "monitor"
                                size: Math.round(14 * GreeterTheme.fontScale)
                                color: sItem.chosen ? GreeterTheme.badgeFg : GreeterTheme.textDim
                            }
                            Text {
                                Layout.fillWidth: true
                                text: sItem.modelData.name
                                color: sItem.chosen ? GreeterTheme.badgeFg : GreeterTheme.text
                                font.family: GreeterTheme.fontFamily
                                font.pixelSize: GreeterTheme.fontSizeSmall
                                font.weight: sItem.chosen ? Font.Bold : Font.DemiBold
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: sArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                GreeterAuth.selectSession(sItem.index);
                                root.expanded = false;
                                root.picked();
                            }
                        }
                    }
                }
            }
        }
    }

    // Bottom-left session trigger pill
    Rectangle {
        id: triggerBtn
        implicitWidth: root.popWidth
        implicitHeight: Math.round(36 * GreeterTheme.fontScale)
        radius: Math.max(8, Math.min(12, GreeterTheme.fieldRadius))
        color: root.interactive && trigArea.containsMouse ? GreeterTheme.pillHoverBg : GreeterTheme.pillBg
        border.width: 1
        border.color: root.expanded ? GreeterTheme.badgeFill : GreeterTheme.border

        Behavior on color { enabled: GreeterTheme.animEnabled; ColorAnimation { duration: 120 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Math.round(11 * GreeterTheme.fontScale)
            anchors.rightMargin: Math.round(11 * GreeterTheme.fontScale)
            spacing: Math.round(8 * GreeterTheme.fontScale)

            GreeterIcon {
                name: "monitor"
                size: Math.round(14 * GreeterTheme.fontScale)
                color: root.expanded ? GreeterTheme.badgeFill : GreeterTheme.text
            }
            Text {
                Layout.fillWidth: true
                text: GreeterAuth.currentSession.name
                color: GreeterTheme.text
                font.family: GreeterTheme.fontFamily
                font.pixelSize: GreeterTheme.fontSizeSmall
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
        }

        MouseArea {
            id: trigArea
            anchors.fill: parent
            enabled: root.interactive
            hoverEnabled: true
            cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.expanded = !root.expanded
        }
    }
}
