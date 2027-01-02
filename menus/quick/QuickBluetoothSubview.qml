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

    MenuBanner {
        icon: BluetoothService.enabled ? "bluetooth" : "bluetooth-off"
        title: "Bluetooth"
        subtitle: BluetoothService.blocked ? "Blocked"
                : !BluetoothService.available ? "Unavailable"
                : !BluetoothService.enabled ? "Off"
                : BluetoothService.connected ? BluetoothService.connectedName : BluetoothService.backendLabel
        trailing: [
            Rectangle {
                visible: BluetoothService.enabled
                enabled: BluetoothService.busyAddress === ""
                implicitWidth: Math.round(28 * Theme.fontScale)
                implicitHeight: implicitWidth
                radius: implicitHeight / 2
                color: scanArea.containsMouse ? Qt.alpha(Theme.badgeFg, 0.28) : Qt.alpha(Theme.badgeFg, 0.16)
                opacity: enabled ? 1.0 : 0.6

                ThemedIcon {
                    id: scanIcon
                    anchors.centerIn: parent
                    name: "refresh"
                    size: Math.round(14 * Theme.fontScale)
                    color: Theme.badgeFg

                    RotationAnimation on rotation {
                        running: root.active && BluetoothService.discovering && Theme.animEnabled
                        from: 0; to: 360; duration: 900; loops: Animation.Infinite
                        onRunningChanged: if (!running) scanIcon.rotation = 0
                    }
                }

                MouseArea {
                    id: scanArea
                    anchors.fill: parent
                    enabled: parent.enabled
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: BluetoothService.toggleScan()
                }
            },
            Rectangle {
                implicitWidth: Math.round(28 * Theme.fontScale)
                implicitHeight: implicitWidth
                radius: implicitHeight / 2
                color: backArea.containsMouse ? Qt.alpha(Theme.badgeFg, 0.28) : Qt.alpha(Theme.badgeFg, 0.16)

                ThemedIcon {
                    anchors.centerIn: parent
                    name: "chevron-left"
                    size: Math.round(14 * Theme.fontScale)
                    color: Theme.badgeFg
                }

                MouseArea {
                    id: backArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.back()
                }
            }
        ]
    }

    MenuCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(8 * Theme.fontScale)

            StyledText {
                Layout.fillWidth: true
                text: "Bluetooth"
                font.weight: Font.Bold
            }
            ThemedSwitch {
                enabled: BluetoothService.available || BluetoothService.blocked
                checked: BluetoothService.enabled
                onToggled: c => BluetoothService.setEnabled(c)
            }
        }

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
