import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Android 16 / M3 Expressive shape-morphing quick-toggle tile:
// full pill when inactive, morphs smoothly into a rounded squircle when active.
// Borderless tonal surface with optional split right chevron for drill-down subviews.
Rectangle {
    id: root

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool active: false
    property bool hasChevron: false
    property bool tileEnabled: true
    property bool morphShape: true
    property bool roundTopLeft: true
    property bool roundTopRight: true
    property bool roundBottomLeft: true
    property bool roundBottomRight: true

    signal toggled()
    signal moreClicked()

    readonly property real _pillR: Math.round(implicitHeight / 2)
    readonly property real _activeR: Math.max(12, Math.min(18, Math.round(16 * Theme.fontScale)))
    readonly property real _tileRadius: root.morphShape
        ? (root.active ? root._activeR : root._pillR)
        : Theme.menuRadius

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: Math.round(58 * Theme.fontScale)
    topLeftRadius: (!Theme.squareJoinedCorners || root.roundTopLeft) ? root._tileRadius : 0
    topRightRadius: (!Theme.squareJoinedCorners || root.roundTopRight) ? root._tileRadius : 0
    bottomLeftRadius: (!Theme.squareJoinedCorners || root.roundBottomLeft) ? root._tileRadius : 0
    bottomRightRadius: (!Theme.squareJoinedCorners || root.roundBottomRight) ? root._tileRadius : 0
    color: root.active ? Theme.badgeFill : Theme.cardBg
    border.width: 0
    opacity: root.tileEnabled ? 1.0 : 0.45
    scale: mainArea.pressed ? 0.97 : 1.0

    Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
    Behavior on scale { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing } }
    Behavior on topLeftRadius { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing } }
    Behavior on topRightRadius { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing } }
    Behavior on bottomLeftRadius { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing } }
    Behavior on bottomRightRadius { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing } }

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
                color: mainArea.containsMouse ? Qt.alpha(root.active ? Theme.badgeFg : Theme.text, 0.10) : "transparent"
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.round(14 * Theme.fontScale)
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
            Layout.topMargin: 12; Layout.bottomMargin: 12
            implicitWidth: 1
            color: root.active ? Qt.alpha(Theme.badgeFg, 0.22) : Qt.alpha(Theme.text, 0.12)
        }

        Item {
            visible: root.hasChevron
            Layout.fillHeight: true
            implicitWidth: Math.round(32 * Theme.fontScale)

            Rectangle {
                anchors.fill: parent
                topRightRadius: root.topRightRadius; bottomRightRadius: root.bottomRightRadius
                color: moreArea.containsMouse ? Qt.alpha(root.active ? Theme.badgeFg : Theme.text, 0.12) : "transparent"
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
