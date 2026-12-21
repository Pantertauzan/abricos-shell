import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Compact Layout tab inside BarSettingsMenu template (workspaces, clock format, language, dock mode).
ColumnLayout {
    id: root
    readonly property var dockIds: ["off", "start", "always"]
    readonly property var clockFormats: ["HH:mm dd/MM/yyyy", "HH:mm", "hh:mm AP", "ddd HH:mm"]
    spacing: Theme.menuSpacing

    MenuCard {
        SectionHeader { text: "Workspaces" }

        SliderRow {
            label: "Workspace Dots"
            from: 1; to: 9; stepSize: 1
            formatter: v => String(Math.round(v))
            value: ConfigService.options.tagCount
            onMoved: v => ConfigService.set("tagCount", Math.round(v))
        }

        SwitchRow {
            label: "Super+Tab Cycling"
            description: "Step through workspaces with Super+Tab"
            checked: ConfigService.options.superTabWorkspaceScroll
            onToggled: c => ConfigService.set("superTabWorkspaceScroll", c)
        }
    }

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

    MenuCard {
        SectionHeader { text: "App Dock Mode" }

        TabStrip {
            model: ["Hidden", "Smart", "Always"]
            currentIndex: Math.max(0, root.dockIds.indexOf(DockService.mode))
            onSelected: idx => DockService.setMode(root.dockIds[idx])
        }
    }
}
