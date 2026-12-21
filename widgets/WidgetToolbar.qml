import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"

// Compact floating action pill shown above (or below near the bar) a hovered unlocked widget:
// label, scale -/+, reset position/scale, and one-click Lock.
Rectangle {
    id: bar

    property string widgetId: ""
    property string label: ""
    property real scaleValue: 1.0
    property real minScale: 0.6
    property real maxScale: 2.0
    property real canvasWidth: 1920
    property real canvasHeight: 1080
    property real frameX: 0
    property real frameY: 0
    property real frameWidth: 100
    property real frameHeight: 100
    property bool shown: false

    readonly property bool hovered: barHover.hovered || minusArea.containsMouse
        || plusArea.containsMouse || resetArea.containsMouse || lockArea.containsMouse
    readonly property int btnSize: Math.round(22 * Theme.fontScale)
    readonly property int gap: 6
    readonly property bool placeBelow: (frameY - implicitHeight - gap) < WidgetService.topInset
    readonly property real idealX: (frameWidth - implicitWidth) / 2
    readonly property real minLocalX: WidgetService.screenMargin - frameX
    readonly property real maxLocalX: canvasWidth - WidgetService.screenMargin - implicitWidth - frameX
    readonly property real idealY: placeBelow ? (frameHeight + gap) : (-implicitHeight - gap)
    readonly property real minLocalY: WidgetService.topInset - frameY
    readonly property real maxLocalY: canvasHeight - WidgetService.screenMargin - implicitHeight - frameY

    x: Math.round(Math.max(minLocalX, Math.min(maxLocalX, idealX)))
    y: Math.round(Math.max(minLocalY, Math.min(maxLocalY, idealY)))
    implicitWidth: row.implicitWidth + Math.round(14 * Theme.fontScale)
    implicitHeight: btnSize + Math.round(8 * Theme.fontScale)
    radius: Theme.badgeRadius
    color: Theme.menuBg
    border.width: Theme.thinBorderWidth
    border.color: Theme.menuBorder
    opacity: shown ? 1 : 0
    visible: opacity > 0.01
    z: 30

    Behavior on opacity {
        enabled: Theme.animEnabled
        NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing }
    }

    HoverHandler { id: barHover }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: Math.round(4 * Theme.fontScale)

        StyledText {
            text: bar.label
            font.pixelSize: Theme.menuFontSizeSmall
            font.weight: Font.Bold
            Layout.rightMargin: Math.round(4 * Theme.fontScale)
        }

        // Scale down (-)
        Rectangle {
            id: minusBtn
            readonly property bool canStep: bar.scaleValue > bar.minScale + 0.01
            implicitWidth: bar.btnSize; implicitHeight: bar.btnSize; radius: Math.max(4, Theme.badgeRadius - 4)
            color: minusBtn.canStep && minusArea.containsMouse ? Theme.surfaceHover : Theme.surface
            StyledText {
                anchors.centerIn: parent; text: "−"; font.weight: Font.Bold
                color: minusBtn.canStep ? Theme.text : Theme.textFaint
            }
            MouseArea {
                id: minusArea; anchors.fill: parent; hoverEnabled: true
                cursorShape: minusBtn.canStep ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: if (minusBtn.canStep) WidgetService.setWidgetScale(bar.widgetId, bar.scaleValue - 0.1)
            }
        }

        StyledText {
            dim: true
            text: Math.round(bar.scaleValue * 100) + "%"
            font.pixelSize: Theme.menuFontSizeSmall
            Layout.minimumWidth: Math.round(32 * Theme.fontScale)
            horizontalAlignment: Text.AlignHCenter
        }

        // Scale up (+)
        Rectangle {
            id: plusBtn
            readonly property bool canStep: bar.scaleValue < bar.maxScale - 0.01
            implicitWidth: bar.btnSize; implicitHeight: bar.btnSize; radius: Math.max(4, Theme.badgeRadius - 4)
            color: plusBtn.canStep && plusArea.containsMouse ? Theme.surfaceHover : Theme.surface
            StyledText {
                anchors.centerIn: parent; text: "+"; font.weight: Font.Bold
                color: plusBtn.canStep ? Theme.text : Theme.textFaint
            }
            MouseArea {
                id: plusArea; anchors.fill: parent; hoverEnabled: true
                cursorShape: plusBtn.canStep ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: if (plusBtn.canStep) WidgetService.setWidgetScale(bar.widgetId, bar.scaleValue + 0.1)
            }
        }

        // Reset position & scale
        Rectangle {
            implicitWidth: bar.btnSize; implicitHeight: bar.btnSize; radius: Math.max(4, Theme.badgeRadius - 4)
            color: resetArea.containsMouse ? Theme.surfaceHover : Theme.surface
            Layout.leftMargin: Math.round(2 * Theme.fontScale)
            ThemedIcon { anchors.centerIn: parent; name: "refresh"; size: Math.round(13 * Theme.fontScale); color: Theme.text }
            MouseArea {
                id: resetArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: WidgetService.resetWidget(bar.widgetId)
            }
        }

        // Lock all widgets (switches to minimal click-through windows)
        Rectangle {
            implicitWidth: bar.btnSize; implicitHeight: bar.btnSize; radius: Math.max(4, Theme.badgeRadius - 4)
            color: lockArea.containsMouse ? Theme.badgeHover : Theme.badgeFill
            ThemedIcon { anchors.centerIn: parent; name: "lock"; size: Math.round(13 * Theme.fontScale); color: Theme.badgeFg }
            MouseArea {
                id: lockArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: WidgetService.setLocked(true)
            }
        }
    }
}
