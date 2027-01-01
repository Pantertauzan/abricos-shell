import QtQuick
import QtQuick.Layouts
import "../services"

// Full-width row button for menus: optional icon, label, optional trailing text.
// `highlighted` draws it with the badge fill (selected item / primary action).
Rectangle {
    id: root

    property string text: ""
    property string icon: ""
    property string trailingText: ""
    property string trailingIcon: ""
    property bool highlighted: false
    property bool danger: false              // urgent color (e.g. Shutdown)
    property int horizontalAlignment: Qt.AlignLeft
    readonly property alias hovered: mouse.containsMouse
    readonly property color fillColor: danger ? Theme.urgent : Theme.badgeFill
    readonly property color fgColor: highlighted ? (danger ? Theme.contrastOn(Theme.urgent) : Theme.badgeFg)
                                   : danger && hovered ? Theme.urgent : Theme.text

    signal clicked()

    implicitHeight: Theme.menuRowHeight
    implicitWidth: row.implicitWidth + Theme.menuPadding * 2
    Layout.fillWidth: true
    radius: implicitHeight / 2
    border.width: 0
    opacity: enabled ? 1.0 : 0.4
    color: highlighted ? (mouse.containsMouse ? Qt.lighter(fillColor, 1.1) : fillColor)
         : mouse.containsMouse ? Theme.surfaceHover : Theme.surface
    scale: mouse.pressed ? 0.97 : mouse.containsMouse ? 1.01 : 1.0

    Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
    Behavior on scale { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing } }

    RowLayout {
        id: row
        anchors.fill: parent
        anchors.leftMargin: Theme.menuPadding * 0.8
        anchors.rightMargin: Theme.menuPadding * 0.8
        spacing: Theme.menuSpacing

        Item {
            Layout.fillWidth: root.horizontalAlignment !== Qt.AlignLeft
            visible: root.horizontalAlignment !== Qt.AlignLeft
        }

        ThemedIcon {
            visible: root.icon !== ""
            name: root.icon
            color: root.fgColor
            size: Theme.menuIconSize
        }

        StyledText {
            text: root.text
            color: root.fgColor
            font.weight: Theme.fontWeight
            Layout.fillWidth: root.horizontalAlignment === Qt.AlignLeft
            Layout.maximumWidth: Math.max(0, row.width - (root.icon !== "" ? Theme.menuIconSize + Theme.menuSpacing : 0))
        }

        StyledText {
            visible: root.trailingText !== ""
            text: root.trailingText
            color: root.highlighted ? root.fgColor : Theme.textDim
            font.pixelSize: Theme.menuFontSizeSmall
        }

        ThemedIcon {
            visible: root.trailingIcon !== ""
            name: root.trailingIcon
            color: root.highlighted ? root.fgColor : Theme.textDim
            size: Math.round(Theme.menuIconSize * 0.78)
        }

        Item {
            Layout.fillWidth: root.horizontalAlignment === Qt.AlignHCenter
            visible: root.horizontalAlignment === Qt.AlignHCenter
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
