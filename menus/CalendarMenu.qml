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
    showTopDivider: true
    bodyPad: Math.round(Theme.menuPadding * 0.9)

    onIsOpenChanged: if (root.isOpen) calCard.goToday()

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Theme.joinedGap

        MenuCard {
            groupPos: "top"
            pad: Math.round(Theme.menuPadding * 0.85)
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(10 * Theme.fontScale)

                Rectangle {
                    implicitWidth: Math.round(34 * Theme.fontScale)
                    implicitHeight: implicitWidth
                    radius: Math.round(implicitHeight / 2)
                    color: Theme.surface

                    ThemedIcon {
                        anchors.centerIn: parent
                        name: "calendar"
                        size: Math.round(18 * Theme.fontScale)
                        color: Theme.accent
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    StyledText {
                        Layout.fillWidth: true
                        text: TimeService.format("dddd, d MMMM")
                        font.pixelSize: Theme.menuFontSize
                        font.weight: Font.Bold
                        color: Theme.text
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: TimeService.format("yyyy · HH:mm")
                        font.pixelSize: Theme.menuFontSizeSmall
                        dim: true
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    visible: !calCard.isCurrentMonth
                    implicitWidth: todayLbl.implicitWidth + Math.round(14 * Theme.fontScale)
                    implicitHeight: Math.round(24 * Theme.fontScale)
                    radius: Math.round(implicitHeight / 2)
                    color: todayArea.containsMouse ? Theme.badgeHover : Theme.badgeFill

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
            }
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
