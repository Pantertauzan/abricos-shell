import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../services"
import "../../components"

// Desktop / background widgets section embedded under the "Widgets" bar in StartThemePage.
// Auto-populates per-widget toggle, display selector, and size slider from WidgetRegistry.
ColumnLayout {
    id: root

    Layout.fillWidth: true
    spacing: Theme.joinedGap

    function screenTargetLabel(screen) {
        if (screen === "*")
            return "All screens";
        if (screen === "")
            return WidgetService.primaryScreenName !== ""
                ? "Primary (" + WidgetService.primaryScreenName + ")" : "Primary";
        return screen;
    }

    function nextScreenTarget(current) {
        const screens = Array.from(Quickshell.screens).map(s => s ? s.name : "").filter(n => n !== "");
        const options = ["", "*"].concat(screens);
        const idx = options.indexOf(current);
        return options[(idx + 1) % options.length];
    }

    MenuCard {
        groupPos: "top"
        SwitchRow {
            label: "Show desktop widgets"
            description: "Draws widgets on the desktop background layer. Off unloads them completely."
            checked: WidgetService.enabled
            onToggled: c => WidgetService.setEnabled(c)
        }

        SwitchRow {
            label: "Lock widget positions"
            description: "On = click-through & minimal RAM. Off = hover any widget to drag, scale, or reset (Shift skips snap)."
            checked: WidgetService.locked
            onToggled: c => WidgetService.setLocked(c)
        }

        MenuButton {
            icon: "refresh"
            text: "Reset widget layout"
            trailingText: "Defaults"
            onClicked: WidgetService.resetAll()
        }
    }

    MenuCard {
        groupPos: "bottom"
        Repeater {
            model: WidgetRegistry.types

            delegate: ColumnLayout {
                id: row

                required property var modelData
                readonly property string widgetType: String(modelData)
                readonly property var meta: WidgetRegistry.meta(widgetType)
                readonly property var entry: WidgetService.firstOfType(widgetType)
                readonly property bool isOn: entry !== null && entry.enabled

                Layout.fillWidth: true
                spacing: Math.round(Theme.menuSpacing * 0.65)

                SwitchRow {
                    label: row.meta ? row.meta.label : row.widgetType
                    description: row.meta ? row.meta.description : ""
                    checked: row.isOn
                    onToggled: c => WidgetService.setTypeEnabled(row.widgetType, c)
                }

                ColumnLayout {
                    visible: row.isOn && row.entry !== null
                    Layout.fillWidth: true
                    Layout.leftMargin: Math.round(6 * Theme.fontScale)
                    spacing: Math.round(Theme.menuSpacing * 0.5)

                    MenuButton {
                        icon: "monitor"
                        text: "Display"
                        trailingText: root.screenTargetLabel(row.entry ? row.entry.screen : "")
                        onClicked: {
                            if (row.entry)
                                WidgetService.setWidgetScreen(row.entry.id, root.nextScreenTarget(row.entry.screen));
                        }
                    }

                    SliderRow {
                        label: "Size"
                        from: row.meta ? (row.meta.minScale ?? 0.6) : 0.6
                        to: row.meta ? (row.meta.maxScale ?? 2.0) : 2.0
                        stepSize: 0.05
                        formatter: v => Math.round(v * 100) + "%"
                        value: row.entry ? row.entry.scale : 1.0
                        onMoved: v => {
                            if (row.entry)
                                WidgetService.setWidgetScale(row.entry.id, v);
                        }
                    }
                }
            }
        }

        StyledText {
            dim: true
            text: "Tip: Hover an unlocked widget on your desktop for quick resize, reset, and lock buttons."
            wrapMode: Text.WordWrap
            font.pixelSize: Theme.menuFontSizeSmall
            Layout.fillWidth: true
        }
    }
}
