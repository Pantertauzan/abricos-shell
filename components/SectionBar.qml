import QtQuick
import QtQuick.Layouts
import "../services"

// Titled horizontal section bar with a left accent stripe and optional right-aligned badge.
Rectangle {
    id: root

    property string title: ""
    property string badge: ""
    // Stacked box grouping: "" (standalone/badgeRadius), "top", "middle", or "bottom".
    property string groupPos: ""
    property real barRadius: groupPos !== "" ? Theme.menuRadius : Theme.badgeRadius

    readonly property bool _roundTop: !Theme.squareJoinedCorners || (root.groupPos !== "middle" && root.groupPos !== "bottom")
    readonly property bool _roundBottom: !Theme.squareJoinedCorners || (root.groupPos !== "top" && root.groupPos !== "middle")

    Layout.fillWidth: true
    implicitHeight: Math.round(30 * Theme.fontScale)
    topLeftRadius: root._roundTop ? root.barRadius : 0
    topRightRadius: root._roundTop ? root.barRadius : 0
    bottomLeftRadius: root._roundBottom ? root.barRadius : 0
    bottomRightRadius: root._roundBottom ? root.barRadius : 0
    color: Theme.cardBg
    border.width: Math.max(1, Theme.thinBorderWidth)
    border.color: Theme.cardBorder

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Math.round(Theme.menuPadding * 0.75)
        anchors.rightMargin: Math.round(Theme.menuPadding * 0.75)
        spacing: Math.round(8 * Theme.fontScale)

        Rectangle {
            implicitWidth: Math.max(3, Math.round(3 * Theme.fontScale))
            implicitHeight: Math.round(14 * Theme.fontScale)
            radius: 2
            color: Theme.badgeFill
        }

        StyledText {
            text: root.title
            font.weight: Font.Bold
            Layout.fillWidth: true
        }

        StyledText {
            visible: root.badge !== ""
            text: root.badge
            dim: true
            font.pixelSize: Theme.menuFontSizeSmall
        }
    }
}
