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

    RowLayout {
        Layout.fillWidth: true
        spacing: Math.round(6 * Theme.fontScale)

        CircleIconButton { icon: "chevron-left"; onClicked: root.back() }
        ColumnLayout {
            Layout.fillWidth: true; spacing: 0
            StyledText { text: "Wi-Fi"; font.weight: Font.Bold }
            StyledText { text: NetworkService.backendLabel; dim: true; font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1) }
        }
        CircleIconButton {
            visible: NetworkService.wifiEnabled; icon: "refresh"
            enabled: !NetworkService.scanning; spinning: root.active && NetworkService.scanning
            onClicked: NetworkService.scan()
        }
        ThemedSwitch { checked: NetworkService.wifiEnabled; onToggled: c => NetworkService.setWifiEnabled(c) }
    }

    MenuCard {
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
