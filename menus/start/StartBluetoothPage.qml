import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Start Menu Bluetooth page with toggle and device list.
ColumnLayout {
    id: root

    property bool active: true
    readonly property var shownDevices: root.active && BluetoothService.enabled
        ? BluetoothService.devices.slice(0, 30) : []
    readonly property string statusText: !BluetoothService.daemonInstalled
        ? "BlueZ not installed"
        : BluetoothService.blocked ? "Blocked by rfkill"
        : !BluetoothService.available ? "Start bluetooth.service"
        : !BluetoothService.enabled ? "Bluetooth is off"
        : BluetoothService.connected
          ? ("Connected · " + (BluetoothService.connectedName || "Device")
             + (BluetoothService.connectedBatteryText !== "" ? " · " + BluetoothService.connectedBatteryText : ""))
        : "Not connected"

    spacing: Theme.joinedGap

    MenuCard {
        groupPos: "top"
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
        groupPos: "bottom"
        Layout.fillHeight: true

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

        ListView {
            id: btList
            visible: root.shownDevices.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0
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

        Item {
            visible: !btList.visible
            Layout.fillWidth: true
            Layout.fillHeight: true

            StyledText {
                anchors.centerIn: parent
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                dim: true
                text: !BluetoothService.enabled
                    ? (BluetoothService.blocked ? "Bluetooth is blocked — click Unblock above"
                       : !BluetoothService.available ? "No Bluetooth adapter found"
                       : "Bluetooth is off")
                    : (BluetoothService.discovering ? "Searching…" : "No devices found")
            }
        }
    }
}
