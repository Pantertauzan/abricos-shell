import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"
import "../network"

// Inline Wi-Fi drill-down subview inside QuickSettingsMenu.
ColumnLayout {
    id: root
    property bool active: true
    signal back()
    readonly property var shownNetworks: root.active ? (NetworkService.networks ?? []).slice(0, 8) : []

    onActiveChanged: if (!active) NetworkService.closePrompt()
    spacing: Theme.menuSpacing

    MenuBanner {
        icon: NetworkService.wiredConnected ? "ethernet" : (NetworkService.wifiEnabled ? "wifi" : "wifi-off")
        title: "Wi-Fi"
        subtitle: NetworkService.wiredConnected ? "Ethernet"
                : !NetworkService.wifiEnabled ? "Off"
                : NetworkService.connected ? NetworkService.ssid : NetworkService.backendLabel
        trailing: [
            Rectangle {
                visible: NetworkService.wifiEnabled
                enabled: !NetworkService.scanning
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
                        running: root.active && NetworkService.scanning && Theme.animEnabled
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
                    onClicked: NetworkService.scan()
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
                text: "Wi-Fi"
                font.weight: Font.Bold
            }
            ThemedSwitch {
                checked: NetworkService.wifiEnabled
                onToggled: c => NetworkService.setWifiEnabled(c)
            }
        }

        WifiConnectPrompt { visible: NetworkService.wifiEnabled && NetworkService.promptOpen }

        StyledText {
            visible: !NetworkService.wifiEnabled
            Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; dim: true
            text: NetworkService.backend === "none" ? "No active Wi-Fi daemon detected" : "Wi-Fi is off"
        }

        StyledText {
            visible: NetworkService.wifiEnabled && !NetworkService.promptOpen && NetworkService.lastError !== ""
            Layout.fillWidth: true; wrapMode: Text.WordWrap; color: Theme.urgent
            font.pixelSize: Theme.menuFontSizeSmall; text: NetworkService.lastError
        }

        ListView {
            id: list
            visible: NetworkService.wifiEnabled && root.shownNetworks.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, Math.round(210 * Theme.fontScale))
            clip: true; spacing: Math.round(4 * Theme.fontScale)
            boundsBehavior: Flickable.StopAtBounds
            model: NetworkService.wifiEnabled ? root.shownNetworks : []

            delegate: MenuButton {
                required property var modelData
                width: list.width
                icon: modelData.strength >= 50 ? "wifi" : "wifi-low"
                text: modelData.ssid
                trailingText: NetworkService.connectingSsid === modelData.ssid ? "…" : (modelData.strength + "%")
                trailingIcon: modelData.secure ? "lock" : ""
                highlighted: modelData.active; enabled: !NetworkService.busy
                onClicked: if (!modelData.active) NetworkService.connect(modelData.ssid, modelData.secure)
            }
        }

        MenuButton {
            visible: NetworkService.wifiEnabled && NetworkService.connected
            Layout.fillWidth: true; icon: "wifi-off"; text: "Disconnect"; danger: true
            onClicked: NetworkService.disconnect()
        }
    }
}
