import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../../services"
import "../../components"

// Compact top-bar pill volume slider for SpotifyMenu & SpotifyWidget (speaker icon + fill bar + %).
// Renders icon & text directly (outside ClippingRectangle) so they never blur at any scale.
Rectangle {
    id: root

    property real value: 1.0            // 0..1
    property real uiScale: 1.0
    signal moved(real value)

    readonly property real s: Theme.fontScale * root.uiScale
    readonly property real shown: dragArea.pressed ? dragVal : Math.max(0, Math.min(1, value))
    readonly property string iconName: shown <= 0.005 ? "speaker-mute"
        : shown < 0.35 ? "speaker-low" : "speaker"
    property real dragVal: value

    function _setFromX(px) {
        const v = Math.max(0, Math.min(1, px / Math.max(1, width)));
        dragVal = v;
        root.moved(Math.round(v * 100) / 100);
    }

    implicitWidth: Math.round(132 * root.s)
    implicitHeight: Math.round(26 * root.s)
    radius: Math.round(implicitHeight / 2)
    color: Theme.surface
    antialiasing: true

    // Only the solid fill bar is clipped to the pill curve; icon & label stay crisp on top.
    ClippingRectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Math.round(parent.width * root.shown)
            color: Theme.badgeFill
            antialiasing: true

            Behavior on width {
                enabled: !dragArea.pressed && Theme.animEnabled
                NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing }
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Math.round(9 * root.s)
        anchors.rightMargin: Math.round(9 * root.s)
        spacing: Math.round(6 * root.s)

        ThemedIcon {
            name: root.iconName
            size: Math.round(14 * root.s)
            color: root.shown > 0.16 ? Theme.badgeFg : Theme.text
        }

        Item { Layout.fillWidth: true }

        StyledText {
            text: Math.round(root.shown * 100) + "%"
            font.pixelSize: Math.round(Theme.menuFontSizeSmall * root.uiScale)
            font.weight: Font.Bold
            color: root.shown > 0.72 ? Theme.badgeFg : Theme.text
        }
    }

    MouseArea {
        id: dragArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => root._setFromX(mouse.x)
        onPositionChanged: mouse => { if (pressed) root._setFromX(mouse.x); }
        onWheel: wheel => {
            if (wheel.angleDelta.y === 0) return;
            const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
            root.moved(Math.round(Math.max(0, Math.min(1, root.value + delta)) * 100) / 100);
        }
    }
}
