import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Template Bar Settings tab: core bar & drawer geometry controls + placeholder for future options.
ColumnLayout {
    id: root
    spacing: Theme.menuSpacing

    MenuCard {
        SectionHeader { text: "Bar & Drawers" }

        SliderRow {
            label: "UI Scale"
            from: 0.7; to: 1.5; stepSize: 0.05
            formatter: v => Math.round(v * 100) + "%"
            value: ConfigService.options.uiScale
            onMoved: v => ConfigService.set("uiScale", Math.round(v * 100) / 100)
        }

        SliderRow {
            label: "Bar Height"
            from: 28; to: 44; stepSize: 1
            formatter: v => Math.round(v) + " px"
            value: ConfigService.options.barHeight
            onMoved: v => ConfigService.set("barHeight", Math.round(v))
        }

        SliderRow {
            label: "Drawer Radius"
            from: 8; to: 34; stepSize: 1
            formatter: v => Math.round(v) + " px"
            value: ConfigService.options.drawerRadius
            onMoved: v => ConfigService.set("drawerRadius", Math.round(v))
        }

        SliderRow {
            label: "Ear Fillet"
            from: 0; to: 28; stepSize: 1
            formatter: v => Math.round(v) + " px"
            value: ConfigService.options.earRadius
            onMoved: v => ConfigService.set("earRadius", Math.round(v))
        }

        SliderRow {
            label: "Panel Opacity"
            from: 0.55; to: 1.0; stepSize: 0.02
            formatter: v => Math.round(v * 100) + "%"
            value: ConfigService.options.windowOpacity
            onMoved: v => {
                const val = Math.round(v * 100) / 100;
                ConfigService.set("windowOpacity", val);
                ConfigService.set("islandOpacity", val);
            }
        }
    }

    MenuCard {
        SwitchRow {
            label: "Compositor Blur"
            description: "Request Wayland blur behind bar and drawers"
            checked: ConfigService.options.compositorBlur
            onToggled: c => ConfigService.set("compositorBlur", c)
        }

        SwitchRow {
            label: "Animations"
            description: "Slide and fade transitions"
            checked: ConfigService.options.animationsEnabled
            onToggled: c => ConfigService.set("animationsEnabled", c)
        }
    }

    MenuCard {
        StyledText {
            Layout.fillWidth: true
            text: "Template section — additional bar options can be added here."
            dim: true
            font.pixelSize: Theme.menuFontSizeSmall
            wrapMode: Text.WordWrap
        }
    }
}
