import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Optional label above a single-line text input on a rounded surface.
// Controlled: bind `text` to the source of truth and write it back in `onCommitted`
// (Enter or focus loss, only when the text changed). After a commit the field re-syncs
// to `text`, so rejected or normalised values show what was actually stored.
ColumnLayout {
    id: root

    property string label: ""
    property string text: ""
    property string placeholder: ""
    property alias validator: input.validator
    property real fieldWidth: Math.round(140 * Theme.fontScale)   // implicit width of the box
    readonly property alias editText: input.text                   // live, uncommitted text

    signal committed(string text)

    // Drop local edits and follow `text` again.
    function revert() {
        input.text = Qt.binding(() => root.text);
    }

    spacing: 4
    Layout.fillWidth: true

    StyledText {
        visible: root.label !== ""
        text: root.label
        Layout.fillWidth: true
    }

    Rectangle {
        Layout.fillWidth: true
        implicitWidth: root.fieldWidth
        implicitHeight: Math.round(28 * Theme.fontScale)
        radius: Theme.badgeRadius
        color: input.acceptableInput ? Theme.surface : Qt.tint(Theme.surface, Qt.alpha(Theme.urgent, 0.14))
        border.width: 1
        border.color: !input.acceptableInput ? Theme.urgent
                    : input.activeFocus ? Theme.badgeFill
                    : Theme.border

        Behavior on border.color {
            enabled: Theme.animEnabled
            ColorAnimation { duration: Theme.durFast }
        }

        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: Math.round(Theme.menuPadding * 0.7)
            anchors.rightMargin: Math.round(Theme.menuPadding * 0.7)
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            selectByMouse: true
            text: root.text
            color: Theme.text
            selectionColor: Theme.badgeFill
            selectedTextColor: Theme.badgeFg
            font.family: Theme.fontFamily
            font.pixelSize: Theme.menuFontSize
            font.weight: Theme.fontWeight

            // Fires on Enter and on focus loss (only while the validator accepts the text).
            onEditingFinished: {
                if (input.text !== root.text)
                    root.committed(input.text);
                root.revert();
            }
            // Leaving the field with invalid text discards it.
            onActiveFocusChanged: {
                if (!activeFocus && !acceptableInput)
                    root.revert();
            }
            // Escape discards the edit and still reaches the menu (which closes).
            Keys.onEscapePressed: event => {
                root.revert();
                event.accepted = false;
            }
        }

        StyledText {
            anchors.fill: input
            visible: input.text === "" && !input.activeFocus
            text: root.placeholder
            color: Theme.textFaint
        }
    }
}
