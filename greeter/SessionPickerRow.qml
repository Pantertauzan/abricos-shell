import QtQuick
import QtQuick.Layouts
import "."

// Session type row + expandable inline session list for LoginCard.
ColumnLayout {
    id: root

    property bool expanded: false
    property int rowHeight: Math.round(40 * GreeterTheme.fontScale)
    property int labelWidth: Math.round(108 * GreeterTheme.fontScale)
    readonly property bool interactive: GreeterAuth.sessions.length > 1 && !GreeterAuth.busy && !GreeterAuth.authenticated
    signal picked()

    onInteractiveChanged: if (!root.interactive) root.expanded = false

    Layout.fillWidth: true
    spacing: Math.round(6 * GreeterTheme.fontScale)

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: root.rowHeight
        radius: GreeterTheme.fieldRadius
        color: root.interactive && sessArea.containsMouse ? GreeterTheme.fieldFocusBg : GreeterTheme.fieldBg
        border.width: 1
        border.color: root.expanded ? GreeterTheme.badgeFill : GreeterTheme.border

        Behavior on color { ColorAnimation { duration: 120 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Math.round(12 * GreeterTheme.fontScale)
            anchors.rightMargin: Math.round(10 * GreeterTheme.fontScale)
            spacing: Math.round(8 * GreeterTheme.fontScale)

            Text {
                Layout.preferredWidth: root.labelWidth
                text: "Session type:"
                color: GreeterTheme.textDim
                font.family: GreeterTheme.fontFamily
                font.pixelSize: GreeterTheme.fontSize
                font.weight: Font.Medium
            }
            Text {
                Layout.fillWidth: true
                text: GreeterAuth.currentSession.name
                color: GreeterTheme.text
                font.family: GreeterTheme.fontFamily
                font.pixelSize: GreeterTheme.fontSize
                font.weight: Font.Bold
                elide: Text.ElideRight
            }
            GreeterIcon {
                visible: GreeterAuth.sessions.length > 1
                name: "chevron-right"
                size: Math.round(14 * GreeterTheme.fontScale)
                color: GreeterTheme.badgeFill
                rotation: root.expanded ? 90 : 0
                Behavior on rotation { NumberAnimation { duration: 140 } }
            }
        }

        MouseArea {
            id: sessArea
            anchors.fill: parent
            enabled: root.interactive
            hoverEnabled: true
            cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.expanded = !root.expanded
        }
    }

    Rectangle {
        visible: root.expanded && root.interactive
        Layout.fillWidth: true
        implicitHeight: listCol.implicitHeight + Math.round(10 * GreeterTheme.fontScale)
        radius: GreeterTheme.fieldRadius
        color: GreeterTheme.cardBg
        border.width: 1
        border.color: GreeterTheme.border

        ColumnLayout {
            id: listCol
            anchors.left: parent.left; anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Math.round(5 * GreeterTheme.fontScale)
            spacing: 4

            Repeater {
                model: GreeterAuth.sessions
                delegate: Rectangle {
                    id: sItem
                    required property var modelData
                    required property int index
                    readonly property bool chosen: GreeterAuth.sessionIndex === index

                    Layout.fillWidth: true
                    implicitHeight: Math.round(30 * GreeterTheme.fontScale)
                    radius: Math.max(6, GreeterTheme.fieldRadius - 2)
                    color: chosen ? GreeterTheme.badgeFill
                         : sArea.containsMouse ? GreeterTheme.fieldFocusBg : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10; anchors.rightMargin: 10
                        Text {
                            Layout.fillWidth: true
                            text: sItem.modelData.name
                            color: sItem.chosen ? GreeterTheme.badgeFg : GreeterTheme.text
                            font.family: GreeterTheme.fontFamily
                            font.pixelSize: GreeterTheme.fontSizeSmall
                            font.weight: sItem.chosen ? Font.Bold : Font.Normal
                            elide: Text.ElideRight
                        }
                        Text {
                            text: String(sItem.modelData.type || "wayland").toUpperCase()
                            color: sItem.chosen ? Qt.alpha(GreeterTheme.badgeFg, 0.75) : GreeterTheme.textFaint
                            font.family: GreeterTheme.fontFamily
                            font.pixelSize: Math.round(10 * GreeterTheme.fontScale)
                        }
                    }

                    MouseArea {
                        id: sArea
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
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
