import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"
import "../notifications"

// Notification Center page inside StartMenu (Bell nav tab): DND toggle, Clear All, and history.
ColumnLayout {
    id: root

    spacing: Theme.joinedGap

    MenuCard {
        groupPos: "top"
        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(Theme.menuSpacing * 0.7)

            ThemedIcon { name: "bell"; size: Theme.menuIconSize; color: Theme.badgeFill }
            StyledText {
                text: "Notification Center"
                font.pixelSize: Theme.menuFontSizeLarge
                font.weight: Font.Bold
                Layout.fillWidth: true
            }
            MenuButton {
                visible: NotificationService.history.length > 0
                Layout.fillWidth: false
                implicitHeight: Math.round(Theme.menuRowHeight * 0.8)
                text: "Clear all"
                danger: true
                onClicked: NotificationService.clearHistory()
            }
        }

        SwitchRow {
            label: "Do Not Disturb"
            description: "Silence popups while still logging notifications here"
            checked: NotificationService.dnd
            onToggled: c => NotificationService.dnd = c
        }
    }

    NotificationHistoryList { groupPos: "bottom"; Layout.fillHeight: true }
}
