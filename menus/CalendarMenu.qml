import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"
import "start"

// Right attached Calendar drawer positioned like QuickSettingsMenu (triggered by clicking ClockCluster).
AttachedDrawer {
    id: root

    edge: "right"
    panelWidth: Math.round(345 * Theme.fontScale)
    showTopDivider: false
    bodyPad: Math.round(Theme.menuPadding * 0.9)

    onIsOpenChanged: if (root.isOpen) calCard.goToday()

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Theme.joinedGap

        MenuBanner {
            groupPos: "top"
            icon: "calendar"
            title: TimeService.format("dddd, d MMMM")
            uppercase: false
            subtitle: TimeService.format("yyyy · HH:mm")
            trailing: [
                Rectangle {
                    visible: !calCard.isCurrentMonth
                    implicitWidth: todayLbl.implicitWidth + Math.round(16 * Theme.fontScale)
                    implicitHeight: Math.round(26 * Theme.fontScale)
                    radius: Math.round(implicitHeight / 2)
                    color: todayArea.containsMouse ? Qt.alpha(Theme.badgeFg, 0.28) : Qt.alpha(Theme.badgeFg, 0.16)

                    StyledText {
                        id: todayLbl
                        anchors.centerIn: parent
                        text: "Today"
                        font.pixelSize: Theme.menuFontSizeSmall
                        font.weight: Font.Bold
                        color: Theme.badgeFg
                    }

                    MouseArea {
                        id: todayArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: calCard.goToday()
                    }
                }
            ]
        }

        StartCalendarCard {
            id: calCard
            groupPos: "bottom"
            active: true
            monthFormat: "MMMM yyyy"
            cellSize: Math.round(32 * Theme.fontScale)
            pad: Math.round(Theme.menuPadding * 0.85)
            spacing: Math.round(8 * Theme.fontScale)
        }
    }
}
