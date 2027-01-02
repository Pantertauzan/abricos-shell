import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"
import "../notifications"

// Notification Center page inside StartMenu (Bell nav tab): MenuBanner, DND toggle, and history.
ColumnLayout {
    id: root

    spacing: Theme.menuSpacing

    MenuBanner {
        compact: true
        icon: "bell"
        title: "Notification Center"
        subtitle: NotificationService.history.length > 0
            ? (NotificationService.history.length + " logged · " + (NotificationService.dnd ? "DND On" : "Active"))
            : (NotificationService.dnd ? "Do Not Disturb is on" : "All caught up")
        trailing: [
            Rectangle {
                visible: NotificationService.history.length > 0
                implicitWidth: clearLbl.implicitWidth + Math.round(16 * Theme.fontScale)
                implicitHeight: Math.round(28 * Theme.fontScale)
                radius: implicitHeight / 2
                color: clearArea.containsMouse ? Theme.urgent : Qt.alpha(Theme.badgeFg, 0.16)

                StyledText {
                    id: clearLbl
                    anchors.centerIn: parent
                    text: "Clear all"
                    font.pixelSize: Theme.menuFontSizeSmall
                    font.weight: Font.Bold
                    color: clearArea.containsMouse ? Theme.contrastOn(Theme.urgent) : Theme.badgeFg
                }

                MouseArea {
                    id: clearArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: NotificationService.clearHistory()
                }
            }
        ]
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: Theme.joinedGap

        MenuCard {
            groupPos: "top"
            SwitchRow {
                label: "Do Not Disturb"
                description: "Silence popups while still logging notifications here"
                checked: NotificationService.dnd
                onToggled: c => NotificationService.dnd = c
            }
        }

        NotificationHistoryList { groupPos: "bottom"; Layout.fillHeight: true }
    }
}
