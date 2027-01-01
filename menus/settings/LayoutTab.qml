import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Compact Layout tab inside BarSettingsMenu template (workspaces, clock format, language).
ColumnLayout {
    id: root
    readonly property var clockFormats: ["HH:mm dd/MM/yyyy", "HH:mm", "hh:mm AP", "ddd HH:mm"]
    spacing: Theme.joinedGap

    MenuCard {
        groupPos: "top"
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
        groupPos: "middle"
        SectionHeader { text: "Active Window" }

        SliderRow {
            label: "Max Width"
            from: 80; to: 500; stepSize: 10
            formatter: v => Math.round(v) + " px"
            value: Math.max(80, Math.min(500, ConfigService.options.windowTitleMaxWidth))
            onMoved: v => ConfigService.set("windowTitleMaxWidth", Math.round(v))
        }
    }

    MenuCard {
        groupPos: "middle"
        SectionHeader { text: "Boxes" }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.menuSpacing

            StyledText {
                text: "Meeting Corners"
                font.pixelSize: Theme.menuFontSizeSmall
                dim: true
            }

            TabStrip {
                Layout.fillWidth: true
                model: ["Square", "Round"]
                currentIndex: Theme.squareJoinedCorners ? 0 : 1
                onSelected: idx => ConfigService.set("joinedBoxesSquare", idx === 0)
            }
        }
    }

    MenuCard {
        groupPos: "bottom"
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
