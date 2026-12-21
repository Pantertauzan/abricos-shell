import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"
import "../network"

// Start Menu Network page with detected Wi-Fi daemon badge + path, toggle, Ethernet pill, and network list.
ColumnLayout {
    id: root

    property bool active: true
    readonly property var shownNetworks: root.active ? (NetworkService.networks ?? []).slice(0, 10) : []
    readonly property string heroIcon: NetworkService.wiredConnected ? "ethernet"
        : NetworkService.wifiEnabled && NetworkService.connected
          ? (NetworkService.strength >= 50 ? "wifi" : "wifi-low") : "wifi-off"

    onActiveChanged: if (!active) NetworkService.closePrompt()
    spacing: Theme.menuSpacing

    MenuCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(Theme.menuSpacing * 0.8)

            ThemedIcon {
                name: root.heroIcon
                size: Theme.menuIconSize
                color: (NetworkService.wiredConnected || NetworkService.connected) ? Theme.accent : Theme.textDim
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                StyledText {
                    text: "Detected backend: " + NetworkService.backendLabel
                    font.weight: Font.Bold
                    font.pixelSize: Theme.menuFontSizeSmall
                }
                StyledText {
                    visible: NetworkService.daemonPath !== ""
                    text: NetworkService.daemonPath + (NetworkService.wifiDevice !== "" ? " (" + NetworkService.wifiDevice + ")" : "")
                    dim: true
                    font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
                    elide: Text.ElideMiddle
                }
            }
            CircleIconButton {
                icon: "refresh"
                onClicked: NetworkService.redetect()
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
                icon: NetworkService.wifiEnabled ? "wifi" : "wifi-off"
                text: "Wi-Fi"
                trailingText: !NetworkService.wifiEnabled ? "Off"
                            : NetworkService.connected ? NetworkService.ssid : "On"
                highlighted: NetworkService.wifiEnabled
                enabled: !NetworkService.busy
                onClicked: NetworkService.toggleWifi()
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: Theme.menuRowHeight
                radius: Theme.badgeRadius
                color: NetworkService.wiredConnected ? Theme.badgeFill : Theme.surface

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.menuPadding * 0.75
                    anchors.rightMargin: Theme.menuPadding * 0.75
                    spacing: Theme.menuSpacing

                    ThemedIcon {
                        name: "ethernet"; size: Theme.menuIconSize
                        color: NetworkService.wiredConnected ? Theme.badgeFg : Theme.textDim
                    }
                    StyledText {
                        text: NetworkService.wiredConnected ? (NetworkService.wiredName || "Ethernet") : "Ethernet"
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        color: NetworkService.wiredConnected ? Theme.badgeFg : Theme.text
                    }
                    StyledText {
                        text: NetworkService.wiredConnected ? "Up" : "Unplugged"
                        color: NetworkService.wiredConnected ? Qt.alpha(Theme.badgeFg, 0.85) : Theme.textDim
                        font.pixelSize: Theme.menuFontSizeSmall
                    }
                }
            }
        }
    }

    MenuCard {
        RowLayout {
            Layout.fillWidth: true
            SectionHeader { Layout.fillWidth: true; text: "Networks"; showLine: false }
            CircleIconButton {
                visible: NetworkService.wifiEnabled; icon: "refresh"
                enabled: !NetworkService.scanning; spinning: root.active && NetworkService.scanning
                onClicked: NetworkService.scan()
            }
        }

        StyledText {
            visible: NetworkService.conflictWarning !== ""
            Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap; text: NetworkService.conflictWarning
            color: Theme.urgent; font.pixelSize: Theme.menuFontSizeSmall
        }

        StyledText {
            visible: !NetworkService.wifiEnabled && NetworkService.conflictWarning === ""
            Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: NetworkService.backend === "none"
                ? "No active Wi-Fi daemon detected (NetworkManager, iwd, wpa_supplicant, or ConnMan)"
                : "Wi-Fi is turned off"
            dim: true; font.pixelSize: Theme.menuFontSizeSmall
        }

        WifiConnectPrompt { visible: NetworkService.wifiEnabled && NetworkService.promptOpen }

        StyledText {
            visible: NetworkService.wifiEnabled && !NetworkService.promptOpen && NetworkService.lastError !== ""
            Layout.fillWidth: true; wrapMode: Text.WordWrap; text: NetworkService.lastError
            color: Theme.urgent; font.pixelSize: Theme.menuFontSizeSmall
        }

        ListView {
            id: netList
            visible: NetworkService.wifiEnabled && root.shownNetworks.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, Math.round(190 * Theme.fontScale))
            clip: true; spacing: Math.round(Theme.menuSpacing * 0.5)
            boundsBehavior: Flickable.StopAtBounds
            model: NetworkService.wifiEnabled ? root.shownNetworks : []

            delegate: MenuButton {
                required property var modelData
                readonly property bool isConnecting: NetworkService.connectingSsid === modelData.ssid

                width: netList.width
                icon: modelData.strength >= 50 ? "wifi" : "wifi-low"
                text: modelData.ssid
                trailingText: isConnecting ? "Connecting…" : (modelData.strength + "%")
                trailingIcon: modelData.secure ? "lock" : ""
                highlighted: modelData.active; enabled: !NetworkService.busy
                onClicked: if (!modelData.active) NetworkService.connect(modelData.ssid, modelData.secure)
            }
        }

        StyledText {
            visible: NetworkService.wifiEnabled && root.shownNetworks.length === 0
            Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
            text: NetworkService.scanning ? "Scanning…" : "No networks found"; dim: true
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.menuSpacing

            MenuButton {
                visible: NetworkService.wifiEnabled && !NetworkService.promptOpen
                Layout.fillWidth: true; icon: "wifi"; text: "Add hidden network…"
                enabled: !NetworkService.busy
                onClicked: NetworkService.openPrompt("", true)
            }
            MenuButton {
                visible: NetworkService.wifiEnabled && NetworkService.connected
                Layout.fillWidth: true; icon: "wifi-off"; text: "Disconnect"
                danger: true; enabled: !NetworkService.busy
                onClicked: NetworkService.disconnect()
            }
        }
    }
}
