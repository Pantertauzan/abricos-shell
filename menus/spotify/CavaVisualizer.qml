import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Bottom Cava audio visualizer card for SpotifyMenu & SpotifyWidget.
// Uses integer-snapped bar geometry + native uiScale for crisp, non-blurry soundbars.
MenuCard {
    id: root

    property bool active: false
    property real uiScale: 1.0
    property real barHeight: Math.round(34 * Theme.fontScale * uiScale)
    property bool _acquired: false

    readonly property real s: Theme.fontScale * root.uiScale
    readonly property int maxBarHeight: Math.round(barHeight)
    readonly property int count: CavaService.barCount

    function _syncHold(on) {
        if (on === root._acquired)
            return;
        root._acquired = on;
        if (on) CavaService.acquire();
        else CavaService.release();
    }

    pad: Math.round(Theme.menuPadding * 0.75 * root.uiScale)
    spacing: Math.round(6 * root.s)

    Component.onCompleted: if (root.active) root._syncHold(true)
    onActiveChanged: root._syncHold(root.active)
    Component.onDestruction: root._syncHold(false)

    Item {
        id: stage
        Layout.fillWidth: true
        implicitHeight: root.maxBarHeight

        readonly property int gap: Math.max(2, Math.round(4 * root.s))
        readonly property int barW: Math.max(3, Math.floor((width - gap * (root.count - 1)) / Math.max(1, root.count)))

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            height: stage.height
            spacing: stage.gap

            Repeater {
                model: root.count

                delegate: Item {
                    required property int index
                    readonly property real level: CavaService.bars[index] ?? 0
                    readonly property int pillH: Math.max(stage.barW, Math.round(stage.barW + (stage.height - stage.barW) * level))

                    width: stage.barW
                    height: stage.height

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: stage.barW
                        height: parent.pillH
                        radius: Math.floor(width / 2)
                        antialiasing: true
                        color: parent.level > 0.03 ? Theme.badgeFill : Theme.textFaint
                        opacity: parent.level > 0.03 ? Math.min(1.0, 0.55 + 0.45 * parent.level) : 0.45

                        Behavior on height {
                            enabled: Theme.animEnabled
                            NumberAnimation { duration: Theme.dur(70); easing.type: Easing.OutQuad }
                        }
                        Behavior on color {
                            enabled: Theme.animEnabled
                            ColorAnimation { duration: Theme.durFast }
                        }
                    }
                }
            }
        }
    }

    StyledText {
        visible: !CavaService.available
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        text: "Install cava for live audio visualizer"
        dim: true
        font.pixelSize: Math.round(Theme.menuFontSizeSmall * root.uiScale)
    }
}
