import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../../services"
import "../../components"

// Card 1 of SpotifyMenu & SpotifyWidget: top pill + crisp volume slider + rotating vinyl album cover.
MenuCard {
    id: root

    property bool active: false
    property real uiScale: 1.0

    readonly property real s: Theme.fontScale * root.uiScale
    readonly property int artSize: Math.round(88 * root.s)
    readonly property int artDecodeSize: Math.min(640, Math.max(256, Math.round(root.artSize * 3)))
    readonly property string artSource: SpotifyService.artUrl || (SpotifyService.player?.trackArtUrl ?? "")

    pad: Math.round(Theme.menuPadding * root.uiScale)
    spacing: Math.round(Theme.menuSpacing * root.uiScale)

    RowLayout {
        Layout.fillWidth: true
        spacing: Math.round(8 * root.s)

        Rectangle {
            implicitWidth: badgeRow.implicitWidth + Math.round(16 * root.s)
            implicitHeight: Math.round(26 * root.s)
            radius: Math.round(implicitHeight / 2)
            color: Theme.surface

            RowLayout {
                id: badgeRow
                anchors.centerIn: parent
                spacing: Math.round(6 * root.s)

                Rectangle {
                    implicitWidth: Math.round(6 * root.s)
                    implicitHeight: implicitWidth
                    radius: implicitWidth / 2
                    color: SpotifyService.isPlaying ? Theme.badgeFill : Theme.textFaint
                }
                StyledText {
                    text: "Spotify"
                    font.pixelSize: Math.round(Theme.menuFontSizeSmall * root.uiScale)
                }
            }
        }

        Item { Layout.fillWidth: true }

        SpotifyVolumePill {
            visible: SpotifyService.volumeSupported
            uiScale: root.uiScale
            value: SpotifyService.volume
            onMoved: v => SpotifyService.setVolume(v)
        }

        ThemedIcon {
            name: "spotify"
            size: Math.round(20 * root.s)
            color: Theme.badgeFill
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Math.round(Theme.menuSpacing * root.uiScale)

        Item {
            Layout.preferredWidth: root.artSize
            Layout.preferredHeight: root.artSize

            // Stationary circular clip mask keeps outer edge & spindle hole pixel-sharp while inner art spins.
            ClippingRectangle {
                anchors.fill: parent
                radius: Math.round(width / 2)
                color: Theme.surface
                antialiasing: true

                ThemedIcon {
                    anchors.centerIn: parent
                    visible: art.status !== Image.Ready
                    name: "spotify"
                    size: Math.round(root.artSize * 0.42)
                    color: Theme.textFaint
                }

                Image {
                    id: art
                    anchors.fill: parent
                    visible: status === Image.Ready
                    source: root.active ? root.artSource : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    smooth: true
                    mipmap: true
                    antialiasing: true
                    sourceSize.width: root.artDecodeSize
                    sourceSize.height: root.artDecodeSize
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: Math.round(width / 2)
                color: "transparent"
                border.width: Math.max(1, Math.round(Theme.thinBorderWidth * root.uiScale))
                border.color: Theme.border
                antialiasing: true
            }

            Rectangle {
                anchors.centerIn: parent
                width: Math.max(16, Math.round(root.artSize * 0.24))
                height: width
                radius: width / 2
                color: "transparent"
                border.width: 1
                border.color: Theme.border
                opacity: 0.5
                antialiasing: true
            }

            Rectangle {
                anchors.centerIn: parent
                width: Math.max(8, Math.round(root.artSize * 0.12))
                height: width
                radius: width / 2
                color: Theme.cardBg
                border.width: 1
                border.color: Theme.border
                antialiasing: true
            }

            FrameAnimation {
                running: root.active && SpotifyService.isPlaying && Theme.animEnabled
                onTriggered: art.rotation = (art.rotation + frameTime * 36.0) % 360.0
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Math.max(2, Math.round(3 * root.uiScale))

            StyledText {
                Layout.fillWidth: true
                text: SpotifyService.title || "Unknown title"
                font.pixelSize: Math.round(Theme.menuFontSizeLarge * root.uiScale)
                font.weight: Font.Bold
                wrapMode: Text.Wrap
                maximumLineCount: 2
            }
            StyledText {
                Layout.fillWidth: true
                visible: text !== ""
                text: SpotifyService.artist ?? ""
                font.pixelSize: Math.round(Theme.menuFontSize * root.uiScale)
                dim: true
            }
            StyledText {
                Layout.fillWidth: true
                visible: text !== ""
                text: SpotifyService.album ?? ""
                color: Theme.textFaint
                font.pixelSize: Math.round(Theme.menuFontSizeSmall * root.uiScale)
            }
        }
    }
}
