import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// System diagnostics tab inside BarSettingsMenu: detected Wi-Fi & Bluetooth daemons + config/reset.
ColumnLayout {
    id: root

    property bool confirmReset: false
    spacing: Theme.menuSpacing

    onVisibleChanged: if (!visible) { confirmReset = false; resetTimer.stop(); }

    Timer { id: resetTimer; interval: 3000; onTriggered: root.confirmReset = false }

    MenuCard {
        RowLayout {
            Layout.fillWidth: true
            SectionHeader { Layout.fillWidth: true; text: "Detected Daemons"; showLine: false }
            CircleIconButton {
                icon: "refresh"
                onClicked: { NetworkService.redetect(); BluetoothService.redetect(); }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(8 * Theme.fontScale)
            ThemedIcon { name: "wifi"; size: Theme.menuIconSize; color: Theme.accent }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 1
                StyledText { text: "Wi-Fi: " + NetworkService.backendLabel; font.weight: Font.Bold; font.pixelSize: Theme.menuFontSizeSmall }
                StyledText {
                    text: NetworkService.daemonPath || "Not detected"
                    dim: true; elide: Text.ElideMiddle
                    font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(8 * Theme.fontScale)
            ThemedIcon { name: "bluetooth"; size: Theme.menuIconSize; color: Theme.accent }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 1
                StyledText { text: "Bluetooth: " + BluetoothService.backendLabel; font.weight: Font.Bold; font.pixelSize: Theme.menuFontSizeSmall }
                StyledText {
                    text: BluetoothService.daemonPath || "Not detected"
                    dim: true; elide: Text.ElideMiddle
                    font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
                }
            }
        }
    }

    MenuCard {
        SectionHeader { text: "Configuration" }

        StyledText {
            Layout.fillWidth: true
            text: ConfigService.configPath
            dim: true
            font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
            elide: Text.ElideMiddle
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.menuSpacing

            MenuButton {
                Layout.fillWidth: true; Layout.preferredWidth: 1
                text: "Copy Path"
                onClicked: ConfigService.copyConfigPath()
            }
            MenuButton {
                Layout.fillWidth: true; Layout.preferredWidth: 1
                text: "Export"
                onClicked: ConfigService.exportConfig("", false)
            }
        }

        StyledText {
            visible: ConfigService.shareStatus !== ""
            Layout.fillWidth: true
            text: ConfigService.shareStatus
            color: Theme.accent
            font.pixelSize: Theme.menuFontSizeSmall
            wrapMode: Text.WordWrap
        }
    }

    MenuCard {
        MenuButton {
            Layout.fillWidth: true
            icon: "refresh"
            danger: true
            highlighted: root.confirmReset
            horizontalAlignment: Qt.AlignHCenter
            text: root.confirmReset ? "Click again to reset" : "Reset to Defaults"
            onClicked: {
                if (root.confirmReset) {
                    root.confirmReset = false;
                    resetTimer.stop();
                    ConfigService.resetDefaults();
                } else {
                    root.confirmReset = true;
                    resetTimer.restart();
                }
            }
        }
    }
}
