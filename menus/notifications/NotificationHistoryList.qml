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
            readonly property color hdrFill: modelData.critical ? Theme.urgent : Theme.badgeFill
            readonly property color hdrFg: modelData.critical ? Theme.contrastOn(Theme.urgent) : Theme.badgeFg
            readonly property real innerR: Math.max(0, item.radius - item.border.width)

            width: ListView.view ? ListView.view.width : 0
            implicitHeight: itemCol.implicitHeight + item.border.width * 2
            radius: Theme.badgeRadius
            color: Theme.cardBg
            border.width: Math.max(1, Theme.thinBorderWidth)
            border.color: Theme.cardBorder

            ColumnLayout {
                id: itemCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: item.border.width
                spacing: 0

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(26 * Theme.fontScale)
                    topLeftRadius: item.innerR; topRightRadius: item.innerR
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

                Item {
                    readonly property real bodyPad: Math.round(Theme.menuPadding * 0.55)
                    Layout.fillWidth: true
                    implicitHeight: histBodyCol.implicitHeight + bodyPad * 2

                    ColumnLayout {
                        id: histBodyCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: parent.bodyPad
                        spacing: 2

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
}
