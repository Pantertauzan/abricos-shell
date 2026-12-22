import QtQuick
import QtQuick.Layouts
import "../services"

// Rounded search input with a leading icon. Up/Down/Enter are forwarded as signals so a
// list below can be driven from the keyboard; Escape is left to the menu (closes it).
Rectangle {
    id: root

    property alias text: input.text
    property string placeholder: ""
    property string icon: "search"

    signal accepted()
    signal moveUp()
    signal moveDown()

    function focusInput() {
        input.forceActiveFocus();
    }
    function clear() {
        input.text = "";
    }

    Layout.fillWidth: true
    implicitHeight: Math.round(34 * Theme.fontScale)
    radius: Theme.badgeRadius
    color: Theme.surface
    border.width: 1
    border.color: input.activeFocus ? Theme.badgeFill : Theme.cardBorder

    Behavior on border.color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.IBeamCursor
        onPressed: event => { input.forceActiveFocus(); event.accepted = false; }
    }

    ThemedIcon {
        id: glyph
        anchors.left: parent.left
        anchors.leftMargin: Math.round(Theme.menuPadding * 0.7)
        anchors.verticalCenter: parent.verticalCenter
        name: root.icon
        color: Theme.textDim
        size: Math.round(Theme.menuIconSize * 0.9)
    }

    TextInput {
        id: input
        anchors.left: glyph.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.leftMargin: Math.round(Theme.menuSpacing * 0.7)
        anchors.rightMargin: Math.round(Theme.menuPadding * 0.7)
        verticalAlignment: TextInput.AlignVCenter
        clip: true
        selectByMouse: true
        color: Theme.text
        selectionColor: Theme.badgeFill
        selectedTextColor: Theme.badgeFg
        font.family: Theme.fontFamily
        font.pixelSize: Theme.menuFontSize
        font.weight: Theme.fontWeight

        Keys.onUpPressed: root.moveUp()
        Keys.onDownPressed: root.moveDown()
        Keys.onReturnPressed: root.accepted()
        Keys.onEnterPressed: root.accepted()
        Keys.onTabPressed: event => { event.accepted = false; }
        Keys.onBacktabPressed: event => { event.accepted = false; }
        Keys.onEscapePressed: event => {
            event.accepted = false;
        }
    }

    StyledText {
        anchors.fill: input
        verticalAlignment: Text.AlignVCenter
        visible: input.text === ""
        text: root.placeholder
        color: Theme.textFaint
    }
}
