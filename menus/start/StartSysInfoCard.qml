import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Fastfetch-style system info Bento card for Start Menu Dashboard:
// two-column colored label / bold value table (OS, Kernel, WM, Packages, Uptime).
MenuCard {
    id: root

    pad: Math.round(Theme.menuPadding * 0.8)
    spacing: 0

    GridLayout {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
        columns: 2
        columnSpacing: Math.round(14 * Theme.fontScale)
        rowSpacing: Math.round(3 * Theme.fontScale)

        StyledText {
            text: "OS"
            color: Theme.accent
            font.pixelSize: Theme.menuFontSizeSmall
            font.weight: Font.Bold
        }
        StyledText {
            Layout.fillWidth: true
            text: SystemInfoService.os || "Linux"
            color: Theme.text
            font.pixelSize: Theme.menuFontSizeSmall
            font.weight: Font.Bold
            elide: Text.ElideRight
        }

        StyledText {
            text: "Kernel"
            color: Theme.accent
            font.pixelSize: Theme.menuFontSizeSmall
            font.weight: Font.Bold
        }
        StyledText {
            Layout.fillWidth: true
            text: SystemInfoService.kernel || "—"
            color: Theme.text
            font.pixelSize: Theme.menuFontSizeSmall
            font.weight: Font.Bold
            elide: Text.ElideRight
        }

        StyledText {
            text: "WM"
            color: Theme.accent
            font.pixelSize: Theme.menuFontSizeSmall
            font.weight: Font.Bold
        }
        StyledText {
            Layout.fillWidth: true
            text: SystemInfoService.wm || "Mango Stacking"
            color: Theme.text
            font.pixelSize: Theme.menuFontSizeSmall
            font.weight: Font.Bold
            elide: Text.ElideRight
        }

        StyledText {
            text: "Packages"
            color: Theme.accent
            font.pixelSize: Theme.menuFontSizeSmall
            font.weight: Font.Bold
        }
        StyledText {
            Layout.fillWidth: true
            text: SystemInfoService.packages || "—"
            color: Theme.text
            font.pixelSize: Theme.menuFontSizeSmall
            font.weight: Font.Bold
            elide: Text.ElideRight
        }

        StyledText {
            text: "Uptime"
            color: Theme.accent
            font.pixelSize: Theme.menuFontSizeSmall
            font.weight: Font.Bold
        }
        StyledText {
            Layout.fillWidth: true
            text: SystemInfoService.uptime || "—"
            color: Theme.text
            font.pixelSize: Theme.menuFontSizeSmall
            font.weight: Font.Bold
            elide: Text.ElideRight
        }
    }
}
