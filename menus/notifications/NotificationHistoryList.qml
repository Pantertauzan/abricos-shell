import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Shared scrollable notification history card used by NotificationMenu and StartNotificationsPage.
MenuCard {
    id: root

    Layout.fillHeight: true

    Item {
        visible: NotificationService.history.length === 0
        Layout.fillWidth: true
        Layout.fillHeight: true

        StyledText {
            anchors.centerIn: parent
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: "No notifications yet"
            dim: true
        }
    }

    ListView {
        visible: NotificationService.history.length > 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        clip: true
        spacing: Math.round(Theme.menuSpacing * 0.75)
        boundsBehavior: Flickable.StopAtBounds
        model: NotificationService.history

        delegate: Rectangle {
            id: item
            required property var modelData
            readonly property color cardFill: modelData.critical ? Theme.urgent : Theme.badgeFill
            readonly property color fg: modelData.critical ? Theme.contrastOn(Theme.urgent) : Theme.badgeFg
            readonly property real pad: Math.round(Theme.menuPadding * 0.65)
            readonly property string titleText: item.modelData.summary || item.modelData.appName || "Notification"
            readonly property string bodyText: {
                const rawBody = NotificationService.formatBody(item.modelData.body);
                if (rawBody !== "")
                    return rawBody;
                const app = String(item.modelData.appName ?? "");
                const sum = String(item.modelData.summary ?? "");
                return (app !== "" && sum !== "" && app !== sum) ? NotificationService.formatBody(app) : "";
            }

            readonly property string resolvedIcon: item.modelData.iconSource || NotificationService.appIconSource(item.modelData)

            width: ListView.view ? ListView.view.width : 0
            implicitHeight: itemRow.implicitHeight + item.pad * 2
            radius: Theme.badgeRadius
            color: rowMouse.containsMouse ? Qt.lighter(item.cardFill, 1.06) : item.cardFill
            border.width: Math.max(1, Theme.thinBorderWidth)
            border.color: Qt.alpha(item.fg, 0.22)

            MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    NotificationService.openNotificationApp(item.modelData);
                    PopupService.close();
                }
            }

            RowLayout {
                id: itemRow
                anchors.fill: parent
                anchors.margins: item.pad
                spacing: Math.round(Theme.menuSpacing * 0.75)

                Rectangle {
                    id: histIconBox
                    visible: ConfigService.options.notifShowIcons
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: Math.round(32 * Theme.fontScale)
                    implicitHeight: implicitWidth
                    radius: Math.max(6, Math.round(Theme.badgeRadius * 0.7))
                    color: Qt.alpha(item.fg, 0.14)
                    clip: true

                    Image {
                        id: histImg
                        anchors.fill: parent
                        anchors.margins: Math.round(3 * Theme.fontScale)
                        visible: ConfigService.options.notifShowIcons && item.resolvedIcon !== "" && status === Image.Ready
                        source: ConfigService.options.notifShowIcons ? item.resolvedIcon : ""
                        sourceSize: Qt.size(histIconBox.implicitWidth * 2, histIconBox.implicitHeight * 2)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        asynchronous: true
                    }
                    ThemedIcon {
                        anchors.centerIn: parent
                        visible: !histImg.visible
                        name: "bell"
                        size: Math.round(Theme.menuIconSize * 0.9)
                        color: item.fg
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: Math.round(2 * Theme.fontScale)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(Theme.menuSpacing * 0.5)

                        StyledText {
                            Layout.fillWidth: true
                            text: item.titleText
                            color: item.fg
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }
                        StyledText {
                            text: item.modelData.timeText
                            color: Qt.alpha(item.fg, 0.68)
                            font.pixelSize: Theme.menuFontSizeSmall
                        }
                        Rectangle {
                            implicitWidth: Math.round(Theme.menuIconSize * 1.05)
                            implicitHeight: implicitWidth
                            radius: implicitHeight / 2
                            color: closeMouse.containsMouse ? Qt.alpha(item.fg, 0.16) : "transparent"

                            ThemedIcon {
                                anchors.centerIn: parent
                                name: "close"
                                size: Math.round(Theme.menuIconSize * 0.65)
                                color: item.fg
                            }
                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NotificationService.removeHistory(item.modelData.id)
                            }
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: item.bodyText
                        textFormat: Text.StyledText
                        color: Qt.alpha(item.fg, 0.86)
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        font.pixelSize: Theme.menuFontSizeSmall
                    }
                }
            }
        }
    }
}
