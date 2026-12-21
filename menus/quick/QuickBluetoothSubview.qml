import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Inline Bluetooth drill-down subview inside QuickSettingsMenu.
ColumnLayout {
    id: root
    property bool active: true
    signal back()
    readonly property var shownDevices: root.active && BluetoothService.enabled
        ? BluetoothService.devices.slice(0, 8) : []
    spacing: Theme.menuSpacing

    RowLayout {
        Layout.fillWidth: true
        spacing: Math.round(6 * Theme.fontScale)

        CircleIconButton { icon: "chevron-left"; onClicked: root.back() }
        ColumnLayout {
            Layout.fillWidth: true; spacing: 0
            StyledText { text: "Bluetooth"; font.weight: Font.Bold }
            StyledText { text: BluetoothService.backendLabel; dim: true; font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1) }
        }
        CircleIconButton {
            visible: BluetoothService.enabled; icon: "refresh"
            enabled: BluetoothService.busyAddress === ""
            spinning: root.active && BluetoothService.discovering
            onClicked: BluetoothService.toggleScan()
        }
        ThemedSwitch {
            enabled: BluetoothService.available || BluetoothService.blocked
            checked: BluetoothService.enabled
            onToggled: c => BluetoothService.setEnabled(c)
        }
    }

    MenuCard {
        StyledText {
            visible: !BluetoothService.enabled
            Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; dim: true
            text: BluetoothService.blocked ? "Blocked by rfkill (toggle on to unblock)"
                : !BluetoothService.available ? "No adapter available" : "Bluetooth is off"
        }

        ListView {
            id: list
            visible: root.shownDevices.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, Math.round(210 * Theme.fontScale))
            clip: true; spacing: Math.round(4 * Theme.fontScale)
            boundsBehavior: Flickable.StopAtBounds
            model: root.shownDevices

            delegate: RowLayout {
                required property var modelData
                width: list.width; spacing: Math.round(4 * Theme.fontScale)
                MenuButton {
                    Layout.fillWidth: true; icon: "bluetooth"
                    text: modelData.name
                    trailingText: BluetoothService.stateText(modelData)
                    highlighted: modelData.connected
                    enabled: BluetoothService.busyAddress === ""
                    onClicked: BluetoothService.toggleDevice(modelData)
                }
                CircleIconButton {
                    visible: !!modelData.paired; icon: "close"
                    enabled: BluetoothService.busyAddress === ""
                    onClicked: BluetoothService.forgetDevice(modelData)
                }
            }
        }
    }
}
