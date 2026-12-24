import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Compact Layout tab inside BarSettingsMenu template (clock format, language).
ColumnLayout {
    id: root
    readonly property var clockFormats: ["HH:mm dd/MM/yyyy", "HH:mm", "hh:mm AP", "ddd HH:mm"]
    spacing: Theme.menuSpacing

    MenuCard {
        SectionHeader { text: "Clock & Language" }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: Math.round(Theme.menuSpacing * 0.6)
            rowSpacing: Math.round(Theme.menuSpacing * 0.6)

            Repeater {
                model: root.clockFormats
                delegate: MenuButton {
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    text: TimeService.format(modelData)
                    highlighted: ConfigService.options.clockFormat === modelData
                    onClicked: ConfigService.set("clockFormat", modelData)
                }
            }
        }

        TabStrip {
            model: ["English", "Română"]
            currentIndex: ConfigService.options.dateLanguage === "ro" ? 1 : 0
            onSelected: idx => ConfigService.set("dateLanguage", idx === 1 ? "ro" : "en")
        }
    }
}
