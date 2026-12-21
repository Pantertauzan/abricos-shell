import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"
import "../menus/spotify"

// Desktop Spotify widget matching the 3-card Spotify floating menu, with a taller Cava visualizer.
// Sizes natively with widgetScale (no GPU transform scale) so album art, icons, text & soundbars stay sharp.
Item {
    id: root

    // Standard desktop widget contract (injected by DraggableWidgetFrame / LockedWidgetWindow).
    property var widgetData: ({})
    property string screenName: ""
    property real widgetScale: 1.0
    property bool editing: false

    property bool _holding: false
    readonly property real s: Math.max(0.5, root.widgetScale)
    readonly property int scaledWidth: Math.round(350 * Theme.fontScale * root.s)
    readonly property int scaledPad: Math.round(Theme.menuPadding * root.s)
    readonly property int scaledSpacing: Math.round(Theme.menuSpacing * root.s)

    function _syncHold(on) {
        if (on === root._holding)
            return;
        root._holding = on;
        SpotifyService.setMenuOpen(on);
    }

    implicitWidth: Math.max(1, panel.width)
    implicitHeight: Math.max(1, panel.implicitHeight)

    Component.onCompleted: root._syncHold(true)
    Component.onDestruction: root._syncHold(false)

    Rectangle {
        id: panel

        width: root.scaledWidth
        implicitHeight: col.implicitHeight + root.scaledPad * 2
        height: implicitHeight
        radius: Math.round(Theme.menuRadius * root.s)
        color: Theme.menuBg
        border.width: Theme.thinBorderWidth
        border.color: Theme.menuBorder
        antialiasing: true

        Behavior on color { ColorAnimation { duration: Theme.durNormal } }

        FrostSheen { strength: Theme.menuFrostStrength }

        ColumnLayout {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.scaledPad
            spacing: root.scaledSpacing

            MenuCard {
                visible: !SpotifyService.available
                pad: root.scaledPad

                ThemedIcon {
                    Layout.alignment: Qt.AlignHCenter
                    name: "spotify"
                    size: Math.round(Theme.menuIconSize * 2 * root.s)
                    color: Theme.textFaint
                }
                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Spotify is not running"
                    font.pixelSize: Math.round(Theme.menuFontSize * root.s)
                    dim: true
                }
            }

            SpotifyTrackCard {
                visible: SpotifyService.available
                active: true
                uiScale: root.s
            }

            SpotifyControlsCard {
                visible: SpotifyService.available
                uiScale: root.s
            }

            CavaVisualizer {
                visible: SpotifyService.available
                active: SpotifyService.available
                uiScale: root.s
                barHeight: Math.round(76 * Theme.fontScale * root.s)
            }
        }
    }
}
