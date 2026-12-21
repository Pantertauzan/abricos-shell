import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Cursor theme, size, and Windows-style middle-click scroll controls embedded inside StartThemePage
// right between the Theme grid and Desktop Widgets section.
ColumnLayout {
    id: root

    Component.onCompleted: CursorService.ensureLoaded()
    spacing: Theme.menuSpacing

    MenuCard {
        spacing: Math.round(Theme.menuSpacing * 0.85)

        SwitchRow {
            Layout.fillWidth: true
            label: "Windows middle-click scroll"
            description: "Scroll with the middle mouse button and disable middle-click text paste"
            checked: CursorService.middleClickScroll
            onToggled: c => CursorService.setMiddleClickScroll(c)
        }

        SliderRow {
            Layout.fillWidth: true
            label: "Cursor size"
            from: 16
            to: 64
            stepSize: 2
            suffix: " px"
            value: CursorService.currentSize
            onMoved: v => CursorService.setSize(v)
        }

        SectionHeader {
            text: "Cursor Themes"
            trailing: CircleIconButton {
                icon: "refresh"
                enabled: !CursorService.loading
                spinning: root.visible && CursorService.loading
                onClicked: CursorService.refresh()
            }
        }

        MenuButton {
            Layout.fillWidth: true
            icon: "cursor"
            text: "System Default"
            trailingText: CursorService.currentTheme === "" ? "Active" : ""
            highlighted: CursorService.currentTheme === ""
            onClicked: CursorService.setTheme("")
        }

        Repeater {
            model: CursorService.themes

            delegate: MenuButton {
                required property var modelData
                readonly property bool picked: CursorService.currentTheme === modelData.id

                Layout.fillWidth: true
                icon: "cursor"
                text: modelData.name
                trailingText: picked ? "Active" : (modelData.name !== modelData.id ? modelData.id : "")
                highlighted: picked
                onClicked: CursorService.setTheme(modelData.id)
            }
        }

        StyledText {
            visible: CursorService.lastNote !== ""
            Layout.fillWidth: true
            text: CursorService.lastNote
            color: CursorService.lastNote.indexOf("Invalid") >= 0 ? Theme.urgent : Theme.accent
            font.pixelSize: Theme.menuFontSizeSmall
            wrapMode: Text.WordWrap
        }

        StyledText {
            visible: !CursorService.loading && CursorService.themes.length === 0
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: "No extra cursor themes found in /usr/share/icons or ~/.icons"
            dim: true
            font.pixelSize: Theme.menuFontSizeSmall
            wrapMode: Text.WordWrap
        }
    }
}
