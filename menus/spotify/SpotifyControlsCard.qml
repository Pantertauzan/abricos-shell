import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Card 2 of SpotifyMenu & SpotifyWidget: playtime scrubber, timestamps, and transport controls.
MenuCard {
    id: root

    property real uiScale: 1.0
    readonly property real s: Theme.fontScale * root.uiScale

    function formatTime(seconds) {
        const total = Math.max(0, Math.floor(Number(seconds) || 0));
        const sec = total % 60;
        return Math.floor(total / 60) + ":" + (sec < 10 ? "0" : "") + sec;
    }

    component TransportButton: Rectangle {
        id: btn
        property string icon: ""
        signal clicked()

        implicitWidth: Math.round(38 * root.s)
        implicitHeight: implicitWidth
        radius: implicitHeight / 2
        color: btnArea.pressed ? Theme.surfaceHover
             : btnArea.containsMouse ? Theme.surfaceStrong : Theme.surface
        opacity: btn.enabled ? 1.0 : 0.4
        scale: btnArea.pressed ? 0.92 : 1.0

        Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
        Behavior on scale { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing } }

        ThemedIcon {
            anchors.centerIn: parent
            name: btn.icon
            size: Math.round(20 * root.s)
            color: Theme.text
        }
        MouseArea {
            id: btnArea
            anchors.fill: parent
            enabled: btn.enabled
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    pad: Math.round(Theme.menuPadding * root.uiScale)
    spacing: Math.round(Theme.menuSpacing * 0.8 * root.uiScale)

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Math.max(2, Math.round(2 * root.uiScale))

        ThemedSlider {
            id: scrubber
            Layout.fillWidth: true
            from: 0
            to: Math.max(0, SpotifyService.length)
            value: SpotifyService.position
            enabled: SpotifyService.canSeek && SpotifyService.length > 0
            onReleased: v => SpotifyService.seek(v)
        }

        RowLayout {
            Layout.fillWidth: true
            StyledText {
                Layout.fillWidth: true
                text: root.formatTime(scrubber.shownValue)
                dim: true
                font.pixelSize: Math.round(Theme.menuFontSizeSmall * root.uiScale)
            }
            StyledText {
                text: root.formatTime(SpotifyService.length)
                dim: true
                font.pixelSize: Math.round(Theme.menuFontSizeSmall * root.uiScale)
            }
        }
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: Math.round(Theme.menuSpacing * 1.8 * root.uiScale)

        TransportButton {
            icon: "prev"
            enabled: SpotifyService.canGoPrevious
            onClicked: SpotifyService.previous()
        }

        CookiePlayButton {
            playing: SpotifyService.isPlaying
            size: Math.round(48 * root.s)
            iconSize: Math.round(20 * root.s)
            fillColor: Theme.badgeFill
            fgColor: Theme.badgeFg
            enabled: SpotifyService.canTogglePlaying
            onClicked: SpotifyService.togglePlaying()
        }

        TransportButton {
            icon: "next"
            enabled: SpotifyService.canGoNext
            onClicked: SpotifyService.next()
        }
    }
}
