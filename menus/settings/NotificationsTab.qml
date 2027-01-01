import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Notifications settings tab inside BarSettingsMenu: popup corner position, display toggles/sliders, test & clear.
ColumnLayout {
    id: root

    readonly property var positions: [
        { id: "top-left",     label: "Top Left" },
        { id: "top-right",    label: "Top Right" },
        { id: "bottom-left",  label: "Bottom Left" },
        { id: "bottom-right", label: "Bottom Right" }
    ]

    spacing: Theme.joinedGap

    MenuCard {
        groupPos: "top"
        SectionHeader { text: "Popup Position" }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: Theme.joinedGap
            rowSpacing: Theme.joinedGap

            Repeater {
                model: root.positions

                delegate: Rectangle {
                    id: posBtn
                    required property var modelData
                    required property int index

                    readonly property bool selected: ConfigService.options.notifPosition === modelData.id
                    readonly property bool isTop: modelData.id.startsWith("top")
                    readonly property bool isLeft: modelData.id.endsWith("left")
                    readonly property real outerR: Theme.badgeRadius

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: Math.round(38 * Theme.fontScale)
                    topLeftRadius: (!Theme.squareJoinedCorners || index === 0) ? outerR : 0
                    topRightRadius: (!Theme.squareJoinedCorners || index === 1) ? outerR : 0
                    bottomLeftRadius: (!Theme.squareJoinedCorners || index === 2) ? outerR : 0
                    bottomRightRadius: (!Theme.squareJoinedCorners || index === 3) ? outerR : 0
                    color: selected ? (posArea.containsMouse ? Qt.lighter(Theme.badgeFill, 1.1) : Theme.badgeFill)
                         : posArea.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: Math.max(1, Theme.thinBorderWidth)
                    border.color: selected ? Theme.badgeFill : Theme.cardBorder
                    scale: posArea.pressed ? 0.97 : posArea.containsMouse ? 1.01 : 1.0

                    Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
                    Behavior on scale { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.menuPadding * 0.65)
                        anchors.rightMargin: Math.round(Theme.menuPadding * 0.65)
                        spacing: Math.round(8 * Theme.fontScale)

                        Rectangle {
                            implicitWidth: Math.round(28 * Theme.fontScale)
                            implicitHeight: Math.round(18 * Theme.fontScale)
                            radius: Math.max(2, Math.round(3 * Theme.fontScale))
                            clip: true
                            color: posBtn.selected ? Qt.alpha(Theme.badgeFg, 0.16) : Theme.cardBg
                            border.width: 1
                            border.color: posBtn.selected ? Qt.alpha(Theme.badgeFg, 0.55) : Theme.cardBorder

                            Rectangle {
                                width: Math.round(11 * Theme.fontScale)
                                height: Math.round(6 * Theme.fontScale)
                                topLeftRadius: (!posBtn.isTop && !posBtn.isLeft) ? 3 : 0
                                topRightRadius: (!posBtn.isTop && posBtn.isLeft) ? 3 : 0
                                bottomLeftRadius: (posBtn.isTop && !posBtn.isLeft) ? 3 : 0
                                bottomRightRadius: (posBtn.isTop && posBtn.isLeft) ? 3 : 0
                                anchors.top: posBtn.isTop ? parent.top : undefined
                                anchors.bottom: posBtn.isTop ? undefined : parent.bottom
                                anchors.left: posBtn.isLeft ? parent.left : undefined
                                anchors.right: posBtn.isLeft ? undefined : parent.right
                                anchors.margins: 1
                                color: posBtn.selected ? Theme.badgeFg : Theme.badgeFill
                            }
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: posBtn.modelData.label
                            font.pixelSize: Theme.menuFontSizeSmall
                            font.weight: posBtn.selected ? Font.Bold : Theme.fontWeight
                            color: posBtn.selected ? Theme.badgeFg : Theme.text
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: posArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ConfigService.set("notifPosition", posBtn.modelData.id)
                    }
                }
            }
        }
    }

    MenuCard {
        groupPos: "middle"
        SectionHeader { text: "Display" }

        SwitchRow {
            label: "Enable notifications"
            checked: ConfigService.options.notificationsEnabled
            onToggled: c => ConfigService.set("notificationsEnabled", c)
        }

        SwitchRow {
            label: "Do Not Disturb"
            checked: NotificationService.dnd
            onToggled: c => NotificationService.dnd = c
        }

        SwitchRow {
            label: "Show app icons"
            checked: ConfigService.options.notifShowIcons
            onToggled: c => ConfigService.set("notifShowIcons", c)
        }

        SliderRow {
            label: "Auto-dismiss"
            from: 1; to: 20; stepSize: 1
            formatter: v => Math.round(v) + " s"
            value: Math.max(1, Math.min(20, Math.round(ConfigService.options.notificationTimeout / 1000)))
            onMoved: v => ConfigService.set("notificationTimeout", Math.round(v) * 1000)
        }

        SliderRow {
            label: "Popup width"
            from: 240; to: 520; stepSize: 10
            formatter: v => Math.round(v) + " px"
            value: ConfigService.options.notifWidth
            onMoved: v => ConfigService.set("notifWidth", Math.round(v))
        }

        SliderRow {
            label: "Max visible"
            from: 1; to: 8; stepSize: 1
            formatter: v => String(Math.round(v))
            value: ConfigService.options.notifMaxVisible
            onMoved: v => ConfigService.set("notifMaxVisible", Math.round(v))
        }
    }

    MenuCard {
        groupPos: "bottom"

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.menuSpacing

            MenuButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: "bell"
                text: "Send test"
                horizontalAlignment: Qt.AlignHCenter
                onClicked: NotificationService.sendTest()
            }

            MenuButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: "close"
                text: "Clear all"
                danger: true
                horizontalAlignment: Qt.AlignHCenter
                onClicked: {
                    NotificationService.popups.slice().forEach(n => NotificationService.dismiss(n));
                    NotificationService.clearHistory();
                }
            }
        }
    }
}
