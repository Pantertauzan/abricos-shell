import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Shared scrollable notification history card used by NotificationMenu and StartNotificationsPage.
MenuCard {
    id: root

    property real maxListHeight: Math.round(320 * Theme.fontScale)
    Layout.fillHeight: true

    StyledText {
        visible: NotificationService.history.length === 0
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        text: "No notifications yet"
        dim: true
    }

    ListView {
        visible: NotificationService.history.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, root.maxListHeight)
        clip: true
        spacing: Math.round(Theme.menuSpacing * 0.75)
        boundsBehavior: Flickable.StopAtBounds
        model: NotificationService.history

        delegate: Rectangle {
            id: item
            required property var modelData
            readonly property color hdrFill: modelData.critical ? Theme.urgent : Theme.badgeFill
            readonly property color hdrFg: modelData.critical ? Theme.contrastOn(Theme.urgent) : Theme.badgeFg
            readonly property real pad: Math.round(Theme.menuPadding * 0.45)

            width: ListView.view ? ListView.view.width : 0
            implicitHeight: itemCol.implicitHeight + pad * 2
            radius: Theme.badgeRadius
            color: Theme.menuBg
            border.width: Theme.thinBorderWidth
            border.color: Theme.border

            ColumnLayout {
                id: itemCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: item.pad
                spacing: Math.max(2, Theme.thinBorderWidth)

                Rectangle {
                    readonly property real innerR: Math.max(0, Theme.badgeRadius - 3)
                    Layout.fillWidth: true
                    implicitHeight: Math.round(26 * Theme.fontScale)
                    topLeftRadius: innerR; topRightRadius: innerR
                    bottomLeftRadius: 0; bottomRightRadius: 0
                    color: item.hdrFill

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.menuPadding * 0.5)
                        anchors.rightMargin: Math.round(Theme.menuPadding * 0.3)
                        spacing: 6

                        Item {
                            id: histIconBox
                            implicitWidth: Math.round(Theme.menuIconSize * 0.95)
                            implicitHeight: implicitWidth

                            Image {
                                id: histImg
                                anchors.fill: parent
                                visible: ConfigService.options.notifShowIcons && item.modelData.iconSource !== "" && status === Image.Ready
                                source: ConfigService.options.notifShowIcons ? item.modelData.iconSource : ""
                                sourceSize: Qt.size(histIconBox.implicitWidth * 2, histIconBox.implicitHeight * 2)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true; cache: false
                            }
                            ThemedIcon {
                                anchors.centerIn: parent
                                visible: !histImg.visible
                                name: "bell"
                                size: Math.round(Theme.menuIconSize * 0.75)
                                color: item.hdrFg
                            }
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: item.modelData.appName
                            color: item.hdrFg
                            font.pixelSize: Theme.menuFontSizeSmall
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }
                        StyledText {
                            text: item.modelData.timeText
                            color: Qt.alpha(item.hdrFg, 0.8)
                            font.pixelSize: Theme.menuFontSizeSmall
                        }
                        Item {
                            implicitWidth: Math.round(22 * Theme.fontScale)
                            implicitHeight: implicitWidth

                            ThemedIcon {
                                anchors.centerIn: parent
                                name: "close"
                                size: Math.round(Theme.menuIconSize * 0.65)
                                color: item.hdrFg
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NotificationService.removeHistory(item.modelData.id)
                            }
                        }
                    }
                }

                MenuCard {
                    readonly property real innerR: Math.max(0, Theme.badgeRadius - 3)
                    pad: Math.round(Theme.menuPadding * 0.55)
                    spacing: 2
                    topLeftRadius: 0; topRightRadius: 0
                    bottomLeftRadius: innerR; bottomRightRadius: innerR

                    StyledText {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: item.modelData.summary
                        font.weight: Font.Bold
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                    StyledText {
                        Layout.fillWidth: true
                        visible: item.modelData.body !== ""
                        text: NotificationService.formatBody(item.modelData.body)
                        textFormat: Text.StyledText
                        dim: true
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
