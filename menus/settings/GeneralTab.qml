import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Template Bar Settings tab: core bar & drawer geometry controls + placeholder for future options.
ColumnLayout {
    id: root
    spacing: Theme.joinedGap

    MenuCard {
        groupPos: "top"
        SectionHeader { text: "Bar & Drawers" }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.menuSpacing

            StyledText {
                Layout.preferredWidth: Math.round(86 * Theme.fontScale)
                text: "Bar Position"
                font.pixelSize: Theme.menuFontSizeSmall
                dim: true
            }

            TabStrip {
                Layout.fillWidth: true
                model: ["Top", "Bottom"]
                currentIndex: Theme.barAtBottom ? 1 : 0
                onSelected: idx => ConfigService.set("barPosition", idx === 1 ? "bottom" : "top")
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.menuSpacing

            StyledText {
                Layout.preferredWidth: Math.round(86 * Theme.fontScale)
                text: "Bar Style"
                font.pixelSize: Theme.menuFontSizeSmall
                dim: true
            }

            TabStrip {
                Layout.fillWidth: true
                model: ["Full", "Islands"]
                currentIndex: Theme.floatingBar ? 1 : 0
                onSelected: idx => {
                    if (idx === 1) {
                        ConfigService.set("barStyle", "floating");
                        ConfigService.set("drawerStyle", "floating");
                    } else {
                        ConfigService.set("barStyle", "full");
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.menuSpacing

            StyledText {
                Layout.preferredWidth: Math.round(86 * Theme.fontScale)
                text: "Drawer Style"
                font.pixelSize: Theme.menuFontSizeSmall
                dim: true
            }

            TabStrip {
                Layout.fillWidth: true
                model: ["Connected", "Floating"]
                currentIndex: Theme.floatingDrawers ? 1 : 0
                onSelected: idx => {
                    if (idx === 0) {
                        if (Theme.floatingBar)
                            ConfigService.set("barStyle", "full");
                        ConfigService.set("drawerStyle", "connected");
                    } else {
                        ConfigService.set("drawerStyle", "floating");
                    }
                }
            }
        }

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
            visible: !Theme.floatingBar
            label: "Bar Box Radius"
            from: 0; to: 8; stepSize: 1
            formatter: v => Math.round(v) + " px"
            value: Math.min(8, ConfigService.options.barItemRadius)
            onMoved: v => ConfigService.set("barItemRadius", Math.round(v))
        }

        SliderRow {
            label: "Drawer Radius"
            from: 8; to: 34; stepSize: 1
            formatter: v => Math.round(v) + " px"
            value: ConfigService.options.drawerRadius
            onMoved: v => ConfigService.set("drawerRadius", Math.round(v))
        }

        SliderRow {
            label: "Box Radius"
            from: 0; to: 26; stepSize: 1
            formatter: v => Math.round(v) + " px"
            value: ConfigService.options.islandRadius
            onMoved: v => {
                const r = Math.round(v);
                ConfigService.set("islandRadius", r);
                ConfigService.set("notifRadius", r);
                ConfigService.set("badgeRadius", Math.min(15, Math.round(r * 0.85)));
            }
        }

        SliderRow {
            label: "Box Padding"
            from: 6; to: 28; stepSize: 1
            formatter: v => Math.round(v) + " px"
            value: ConfigService.options.windowPadding
            onMoved: v => ConfigService.set("windowPadding", Math.round(v))
        }

        SliderRow {
            visible: !Theme.floatingDrawers
            label: "Ear Fillet"
            from: 0; to: 28; stepSize: 1
            formatter: v => Math.round(v) + " px"
            value: ConfigService.options.earRadius
            onMoved: v => ConfigService.set("earRadius", Math.round(v))
        }
    }

    MenuCard {
        groupPos: "bottom"
        SwitchRow {
            label: "Animations"
            description: "Slide transitions"
            checked: ConfigService.options.animationsEnabled
            onToggled: c => ConfigService.set("animationsEnabled", c)
        }

        SliderRow {
            label: "Animation Speed"
            from: 0.25; to: 2.0; stepSize: 0.05
            enabled: ConfigService.options.animationsEnabled
            opacity: ConfigService.options.animationsEnabled ? 1.0 : 0.45
            formatter: v => (Math.round(v * 100) / 100).toFixed(2).replace(/\.?0+$/, "") + "x"
            value: ConfigService.options.animationSpeed
            onMoved: v => ConfigService.set("animationSpeed", Math.round(v * 100) / 100)
        }
    }
}
