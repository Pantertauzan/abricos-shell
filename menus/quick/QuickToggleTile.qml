import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Windows-style split quick-toggle tile: left side toggles feature, optional right chevron drills into subview.
Rectangle {
    id: root

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool active: false
    property bool hasChevron: false
    property bool tileEnabled: true
    property bool roundTopLeft: true
    property bool roundTopRight: true
    property bool roundBottomLeft: true
    property bool roundBottomRight: true

    signal toggled()
    signal moreClicked()

    readonly property real _tileRadius: Theme.menuRadius

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: Math.round(56 * Theme.fontScale)
    topLeftRadius: (!Theme.squareJoinedCorners || root.roundTopLeft) ? root._tileRadius : 0
    topRightRadius: (!Theme.squareJoinedCorners || root.roundTopRight) ? root._tileRadius : 0
    bottomLeftRadius: (!Theme.squareJoinedCorners || root.roundBottomLeft) ? root._tileRadius : 0
    bottomRightRadius: (!Theme.squareJoinedCorners || root.roundBottomRight) ? root._tileRadius : 0
    color: root.active ? Theme.badgeFill : Theme.cardBg
    border.width: 1
    border.color: root.active ? Qt.lighter(Theme.badgeFill, 1.12) : Theme.cardBorder
    opacity: root.tileEnabled ? 1.0 : 0.45

    Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Rectangle {
                anchors.fill: parent
                topLeftRadius: root.topLeftRadius; bottomLeftRadius: root.bottomLeftRadius
                topRightRadius: root.hasChevron ? 0 : root.topRightRadius
                bottomRightRadius: root.hasChevron ? 0 : root.bottomRightRadius
                color: mainArea.containsMouse ? Qt.alpha(Theme.text, root.active ? 0.12 : 0.08) : "transparent"
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.round(11 * Theme.fontScale)
                anchors.rightMargin: Math.round(8 * Theme.fontScale)
                spacing: Math.round(9 * Theme.fontScale)

                ThemedIcon {
                    name: root.icon
                    size: Math.round(18 * Theme.fontScale)
                    color: root.active ? Theme.badgeFg : Theme.text
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    StyledText {
                        Layout.fillWidth: true
                        text: root.title
                        font.pixelSize: Theme.menuFontSizeSmall
                        font.weight: Font.Bold
                        color: root.active ? Theme.badgeFg : Theme.text
                        elide: Text.ElideRight
                    }
                    StyledText {
                        Layout.fillWidth: true
                        visible: root.subtitle !== ""
                        text: root.subtitle
                        font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
                        color: root.active ? Qt.alpha(Theme.badgeFg, 0.85) : Theme.textDim
                        elide: Text.ElideRight
                    }
                }
            }

            MouseArea {
                id: mainArea
                anchors.fill: parent
                enabled: root.tileEnabled
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggled()
            }
        }

        Rectangle {
            visible: root.hasChevron
            Layout.fillHeight: true
            Layout.topMargin: 10; Layout.bottomMargin: 10
            implicitWidth: 1
            color: root.active ? Qt.alpha(Theme.badgeFg, 0.25) : Theme.cardBorder
        }

        Item {
            visible: root.hasChevron
            Layout.fillHeight: true
            implicitWidth: Math.round(30 * Theme.fontScale)

            Rectangle {
                anchors.fill: parent
                topRightRadius: root.topRightRadius; bottomRightRadius: root.bottomRightRadius
                color: moreArea.containsMouse ? Qt.alpha(Theme.text, root.active ? 0.14 : 0.1) : "transparent"
            }

            ThemedIcon {
                anchors.centerIn: parent
                name: "chevron-right"
                size: Math.round(14 * Theme.fontScale)
                color: root.active ? Theme.badgeFg : Theme.textDim
            }

            MouseArea {
                id: moreArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.moreClicked()
            }
        }
    }
}
