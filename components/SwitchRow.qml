import QtQuick
import QtQuick.Layouts
import "../services"

// Label (+ optional description) with a ThemedSwitch on the right. Controlled.
RowLayout {
    id: root

    property string label: ""
    property string description: ""
    property bool checked: false
    signal toggled(bool checked)

    spacing: Theme.menuSpacing
    Layout.fillWidth: true
    opacity: root.enabled ? 1.0 : 0.5

    Item {
        Layout.fillWidth: true
        implicitHeight: labelCol.implicitHeight

        ColumnLayout {
            id: labelCol
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 1

            StyledText {
                text: root.label
                Layout.fillWidth: true
            }
            StyledText {
                visible: root.description !== ""
                text: root.description
                dim: true
                wrapMode: Text.WordWrap
                font.pixelSize: Theme.menuFontSizeSmall
                Layout.fillWidth: true
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: root.enabled
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggled(!root.checked)
        }
    }

    ThemedSwitch {
        enabled: root.enabled
        checked: root.checked
        onToggled: c => root.toggled(c)
    }
}
