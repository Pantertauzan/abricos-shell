import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Start Menu Bluetooth page with detected BlueZ daemon badge + path, toggle, and device list.
ColumnLayout {
    id: root

    property bool active: true
    readonly property var shownDevices: root.active && BluetoothService.enabled
        ? BluetoothService.devices.slice(0, 10) : []
    readonly property string statusText: !BluetoothService.daemonInstalled
        ? "BlueZ not installed"
        : BluetoothService.blocked ? "Blocked by rfkill"
        : !BluetoothService.available ? "Start bluetooth.service"
        : !BluetoothService.enabled ? "Bluetooth is off"
        : BluetoothService.connected
          ? ("Connected · " + (BluetoothService.connectedName || "Device")
             + (BluetoothService.connectedBatteryText !== "" ? " · " + BluetoothService.connectedBatteryText : ""))
        : "Not connected"

    spacing: Theme.menuSpacing

    MenuCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(Theme.menuSpacing * 0.8)

            ThemedIcon {
                name: BluetoothService.enabled ? "bluetooth" : "bluetooth-off"
                size: Theme.menuIconSize
                color: BluetoothService.daemonActive ? Theme.accent : Theme.textDim
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                StyledText {
                    text: "Detected backend: " + BluetoothService.backendLabel
                    font.weight: Font.Bold
                    font.pixelSize: Theme.menuFontSizeSmall
                }
                StyledText {
                    visible: BluetoothService.daemonPath !== ""
                    text: BluetoothService.daemonPath
                    dim: true
                    font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
                    elide: Text.ElideMiddle
                }
            }
            CircleIconButton {
                icon: "refresh"
                onClicked: BluetoothService.redetect()
            }
        }
    }

    MenuCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.menuSpacing

            MenuButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: BluetoothService.enabled ? "bluetooth" : "bluetooth-off"
                text: "Bluetooth"
                trailingText: BluetoothService.blocked ? "Unblock"
                            : !BluetoothService.available ? "Unavailable"
                            : !BluetoothService.enabled ? "Off"
                            : BluetoothService.connected ? "Connected" : "On"
                highlighted: BluetoothService.enabled
                enabled: BluetoothService.available || BluetoothService.blocked
                onClicked: BluetoothService.toggle()
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: Theme.menuRowHeight
                radius: Theme.badgeRadius
                color: BluetoothService.connected ? Theme.badgeFill : Theme.surface

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.menuPadding * 0.75
                    anchors.rightMargin: Theme.menuPadding * 0.75
                    spacing: Theme.menuSpacing
                    StyledText {
                        Layout.fillWidth: true
                        text: root.statusText
                        color: BluetoothService.connected ? Theme.badgeFg : Theme.textDim
                        font.pixelSize: Theme.menuFontSizeSmall
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    MenuCard {
        RowLayout {
            Layout.fillWidth: true
            SectionHeader { Layout.fillWidth: true; text: "Devices"; showLine: false }
            CircleIconButton {
                visible: BluetoothService.enabled; icon: "refresh"
                enabled: BluetoothService.enabled && BluetoothService.busyAddress === ""
                spinning: root.active && BluetoothService.discovering
                onClicked: BluetoothService.toggleScan()
            }
        }

        StyledText {
            visible: !BluetoothService.enabled
            Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
            text: BluetoothService.blocked ? "Bluetooth is blocked — click Unblock above"
                : !BluetoothService.available ? "No Bluetooth adapter found"
                : "Bluetooth is off"
            dim: true
        }

        ListView {
            id: btList
            visible: root.shownDevices.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, Math.round(200 * Theme.fontScale))
            clip: true; spacing: Math.round(Theme.menuSpacing * 0.5)
            boundsBehavior: Flickable.StopAtBounds
            model: root.shownDevices

            delegate: RowLayout {
                required property var modelData
                width: btList.width
                spacing: Math.round(Theme.menuSpacing * 0.4)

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

        StyledText {
            visible: BluetoothService.enabled && root.shownDevices.length === 0
            Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
            text: BluetoothService.discovering ? "Searching…" : "No devices found"; dim: true
        }
    }
}
