import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Compact Theme tab inside BarSettingsMenu template.
ColumnLayout {
    id: root
    spacing: Theme.joinedGap

    MenuCard {
        groupPos: "top"
        SectionHeader { text: "Presets" }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: Math.round(Theme.menuSpacing * 0.7)
            rowSpacing: Math.round(Theme.menuSpacing * 0.7)

            Repeater {
                model: { void ThemePresets.version; return ThemePresets.names; }

                delegate: Rectangle {
                    id: chip
                    required property string modelData
                    readonly property bool selected: ConfigService.options.themePreset === modelData
                    readonly property var p: ThemePresets.presets[modelData] ?? ({})

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: Math.round(44 * Theme.fontScale)
                    radius: Math.max(8, Theme.badgeRadius - 2)
                    color: chip.selected ? Theme.badgeFill : (chipArea.containsMouse ? Theme.surfaceHover : Theme.surface)
                    border.width: chip.selected ? 2 : 1
                    border.color: chip.selected ? Theme.accent : Theme.cardBorder

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(8 * Theme.fontScale)
                        anchors.rightMargin: Math.round(8 * Theme.fontScale)
                        spacing: Math.round(6 * Theme.fontScale)

                        Rectangle {
                            width: Math.round(14 * Theme.fontScale)
                            height: width
                            radius: width / 2
                            color: chip.p.colorIslandBg ?? Theme.barBg
                            border.width: 2
                            border.color: chip.p.colorBadgeFill ?? Theme.accent
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: chip.modelData
                            font.pixelSize: Theme.menuFontSizeSmall
                            font.weight: chip.selected ? Font.Bold : Font.Medium
                            color: chip.selected ? Theme.badgeFg : Theme.text
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: chipArea; anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: WallpaperService.applyTheme(chip.modelData)
                    }
                }
            }
        }
    }

    MenuCard {
        groupPos: "bottom"
        SectionHeader { text: "Icons, Borders & Titlebars" }

        TabStrip {
            model: ["Minimal", "Default"]
            currentIndex: ConfigService.options.iconPack === "default" ? 1 : 0
            onSelected: idx => ConfigService.set("iconPack", idx === 1 ? "default" : "minimal")
        }

        SwitchRow {
            label: "Sync Mango Border"
            description: "Match window borders to active theme (off disables borders)"
            checked: ConfigService.options.syncMangoBorders
            onToggled: c => ConfigService.set("syncMangoBorders", c)
        }

        SwitchRow {
            label: "Sync Mango Titlebars"
            description: "Match window titlebar colors to active theme"
            checked: ConfigService.options.syncMangoTitlebars
            onToggled: c => ConfigService.set("syncMangoTitlebars", c)
        }
    }
}
