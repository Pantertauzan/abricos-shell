import QtQuick
import QtQuick.Layouts
import "."

// Bottom-left power button with an upward themed menu
// offering Suspend, Reboot (2-click confirm), and Shut down (2-click confirm).
Item {
    id: root

    property bool expanded: false
    property string armedId: ""

    readonly property var actions: [
        { id: "suspend",  label: "Suspend",   icon: "suspend", confirm: false },
        { id: "reboot",   label: "Reboot",    icon: "reboot",  confirm: true  },
        { id: "poweroff", label: "Shut down", icon: "power",   confirm: true  }
    ]

    function close() {
        expanded = false;
        armedId = "";
        disarmTimer.stop();
    }

    function trigger(act) {
        if (act.confirm && armedId !== act.id) {
            armedId = act.id;
            disarmTimer.restart();
            return;
        }
        close();
        GreeterAuth.runPower(act.id);
    }

    implicitWidth: pwrBtn.implicitWidth
    implicitHeight: pwrBtn.implicitHeight

    Timer { id: disarmTimer; interval: 3000; onTriggered: root.armedId = "" }

    // Upward power menu card
    Rectangle {
        visible: root.expanded
        anchors.right: parent.right
        anchors.bottom: pwrBtn.top
        anchors.bottomMargin: Math.round(10 * GreeterTheme.fontScale)
        width: Math.round(210 * GreeterTheme.fontScale)
        implicitHeight: menuCol.implicitHeight + Math.round(16 * GreeterTheme.fontScale)
        radius: Math.max(10, GreeterTheme.cardRadius)
        color: GreeterTheme.popoverBg
        border.width: 1
        border.color: GreeterTheme.border

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: menuCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Math.round(8 * GreeterTheme.fontScale)
            spacing: Math.round(5 * GreeterTheme.fontScale)

            Repeater {
                model: root.actions
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool armed: root.armedId === modelData.id

                    Layout.fillWidth: true
                    implicitHeight: Math.round(34 * GreeterTheme.fontScale)
                    radius: Math.max(6, Math.min(10, GreeterTheme.fieldRadius))
                    color: armed ? GreeterTheme.urgent
                         : rowArea.containsMouse ? GreeterTheme.pillHoverBg : "transparent"

                    Behavior on color { enabled: GreeterTheme.animEnabled; ColorAnimation { duration: 120 } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(10 * GreeterTheme.fontScale)
                        anchors.rightMargin: Math.round(10 * GreeterTheme.fontScale)
                        spacing: Math.round(8 * GreeterTheme.fontScale)

                        GreeterIcon {
                            name: row.modelData.icon
                            size: Math.round(16 * GreeterTheme.fontScale)
                            color: row.armed ? GreeterTheme.urgentFg : GreeterTheme.badgeFill
                        }
                        Text {
                            Layout.fillWidth: true
                            text: row.armed ? "Click again to " + row.modelData.label.toLowerCase()
                                            : row.modelData.label
                            color: row.armed ? GreeterTheme.urgentFg : GreeterTheme.text
                            font.family: GreeterTheme.fontFamily
                            font.pixelSize: GreeterTheme.fontSizeSmall
                            font.weight: row.armed ? Font.Bold : Font.DemiBold
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.trigger(row.modelData)
                    }
                }
            }
        }
    }

    // Minimalist circular power icon button in bottom-right corner
    Rectangle {
        id: pwrBtn
        implicitWidth: Math.round(38 * GreeterTheme.fontScale)
        implicitHeight: implicitWidth
        radius: implicitHeight / 2
        color: root.expanded ? GreeterTheme.badgeFill
             : btnArea.containsMouse ? GreeterTheme.urgent : GreeterTheme.pillBg
        border.width: 1
        border.color: root.expanded ? GreeterTheme.badgeFill
                    : btnArea.containsMouse ? GreeterTheme.urgent : GreeterTheme.border
        scale: btnArea.pressed ? 0.92 : 1.0

        Behavior on color { enabled: GreeterTheme.animEnabled; ColorAnimation { duration: 140 } }
        Behavior on scale { enabled: GreeterTheme.animEnabled; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        GreeterIcon {
            anchors.centerIn: parent
            name: "power"
            size: Math.round(17 * GreeterTheme.fontScale)
            color: root.expanded ? GreeterTheme.badgeFg
                 : btnArea.containsMouse ? GreeterTheme.urgentFg : GreeterTheme.text
        }

        MouseArea {
            id: btnArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (root.expanded) root.close();
                else root.expanded = true;
            }
        }
    }
}
