import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../services"
import "../../components"

// One entry from a QsMenuOpener (DBusMenu): separator, action, checkbox/radio toggle, or submenu.
Item {
    id: root

    required property var entry

    readonly property bool separator: !!(entry?.isSeparator)
    readonly property bool itemEnabled: entry ? entry.enabled !== false : false
    readonly property bool hasSubmenu: !!(entry?.hasChildren)
    readonly property int btnType: entry ? entry.buttonType : QsMenuButtonType.None
    readonly property bool hasToggle: btnType === QsMenuButtonType.CheckBox || btnType === QsMenuButtonType.RadioButton
    readonly property bool checked: entry && entry.checkState === Qt.Checked
    readonly property bool partial: entry && entry.checkState === Qt.PartiallyChecked
    readonly property string iconUrl: entry ? String(entry.icon ?? "") : ""

    signal activated()
    signal openSubmenu(var menuEntry)

    Layout.fillWidth: true
    implicitHeight: root.separator ? Math.max(7, Math.round(Theme.menuSpacing * 1.2)) : Theme.menuRowHeight

    // Hairline separator
    Rectangle {
        visible: root.separator
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: 1
        color: Theme.border
    }

    // Interactive menu item row
    Rectangle {
        visible: !root.separator
        anchors.fill: parent
        radius: Theme.badgeRadius
        opacity: root.itemEnabled ? 1.0 : 0.4
        color: mouse.containsMouse && root.itemEnabled ? Theme.surfaceHover : Theme.surface
        scale: mouse.pressed && root.itemEnabled ? 0.97 : mouse.containsMouse && root.itemEnabled ? 1.01 : 1.0

        Behavior on color {
            enabled: Theme.animEnabled
            ColorAnimation { duration: Theme.durFast }
        }
        Behavior on scale {
            enabled: Theme.animEnabled
            NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.menuPadding * 0.8
            anchors.rightMargin: Theme.menuPadding * 0.8
            spacing: Theme.menuSpacing

            // Checkbox or radio indicator
            Rectangle {
                visible: root.hasToggle
                readonly property real boxPx: Math.max(12, Math.round(Theme.menuIconSize * 0.9))
                Layout.preferredWidth: boxPx
                Layout.preferredHeight: boxPx
                radius: root.btnType === QsMenuButtonType.RadioButton ? boxPx / 2 : Math.max(3, Math.round(boxPx * 0.25))
                color: root.checked || root.partial ? Theme.badgeFill : "transparent"
                border.width: root.checked || root.partial ? 0 : 1
                border.color: Theme.textDim

                ThemedIcon {
                    visible: root.btnType === QsMenuButtonType.CheckBox && root.checked
                    anchors.centerIn: parent
                    name: "check"
                    color: Theme.badgeFg
                    size: Math.max(9, Math.round(parent.boxPx * 0.72))
                }

                Rectangle {
                    visible: root.btnType === QsMenuButtonType.CheckBox && root.partial
                    anchors.centerIn: parent
                    width: Math.round(parent.boxPx * 0.55)
                    height: 2
                    radius: 1
                    color: Theme.badgeFg
                }

                Rectangle {
                    visible: root.btnType === QsMenuButtonType.RadioButton && root.checked
                    anchors.centerIn: parent
                    width: Math.max(5, Math.round(parent.boxPx * 0.45))
                    height: width
                    radius: width / 2
                    color: Theme.badgeFg
                }
            }

            // Optional DBusMenu item icon
            Image {
                visible: root.iconUrl !== "" && status !== Image.Error
                Layout.preferredWidth: Theme.menuIconSize
                Layout.preferredHeight: Theme.menuIconSize
                source: root.iconUrl
                sourceSize.width: Theme.menuIconSize * 2
                sourceSize.height: Theme.menuIconSize * 2
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false
                mipmap: true
            }

            StyledText {
                text: root.entry ? String(root.entry.text ?? "") : ""
                color: Theme.text
                font.weight: Theme.fontWeight
                Layout.fillWidth: true
            }

            ThemedIcon {
                visible: root.hasSubmenu
                name: "chevron-right"
                color: Theme.textDim
                size: Math.max(11, Math.round(Theme.menuIconSize * 0.85))
            }
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            enabled: root.itemEnabled
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (!root.entry)
                    return;
                if (root.hasSubmenu) {
                    root.openSubmenu(root.entry);
                } else {
                    root.entry.triggered();
                    root.activated();
                }
            }
        }
    }
}
