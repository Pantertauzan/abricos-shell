import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../../services"
import "../../components"

// Right tall Media Bento card matching mockup 4: circular rotating artwork with progress ring,
// track metadata, playback controls, and subtle live Cava bars.
MenuCard {
    id: root

    property bool active: true
    readonly property int artSize: Math.round(112 * Theme.fontScale)
    readonly property real progress: SpotifyService.length > 0
        ? Math.max(0, Math.min(1, SpotifyService.position / SpotifyService.length)) : 0

    onActiveChanged: {
        if (active) CavaService.acquire();
        else CavaService.release();
    }
    Component.onCompleted: if (active) CavaService.acquire()
    Component.onDestruction: if (active) CavaService.release()

    pad: Math.round(Theme.menuPadding * 0.9)
    spacing: Math.round(10 * Theme.fontScale)

    Item { Layout.fillHeight: true }

    // Circular album art + progress arc ring
    Item {
        Layout.alignment: Qt.AlignHCenter
        implicitWidth: root.artSize + 14
        implicitHeight: implicitWidth

        Canvas {
            id: ring
            anchors.fill: parent
            property real frac: root.progress
            onFracChanged: requestPaint()
            Component.onCompleted: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                const cx = width / 2, cy = height / 2;
                const r = Math.min(cx, cy) - 3;
                ctx.reset();
                ctx.beginPath();
                ctx.arc(cx, cy, r, 0, Math.PI * 2);
                ctx.strokeStyle = Qt.alpha(Theme.text, 0.16);
                ctx.lineWidth = 3;
                ctx.stroke();

                if (frac > 0.005) {
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * frac);
                    ctx.strokeStyle = Theme.accent;
                    ctx.lineWidth = 3;
                    ctx.lineCap = "round";
                    ctx.stroke();
                }
            }
        }

        ClippingRectangle {
            anchors.centerIn: parent
            width: root.artSize
            height: root.artSize
            radius: Math.round(width / 2)
            color: Theme.surface
            antialiasing: true

            ThemedIcon {
                anchors.centerIn: parent
                visible: art.status !== Image.Ready
                name: "spotify"
                size: Math.round(root.artSize * 0.44)
                color: Theme.textFaint
            }

            Image {
                id: art
                anchors.fill: parent
                visible: status === Image.Ready
                source: root.active ? (SpotifyService.artUrl || "") : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                smooth: true
            }
        }

        FrameAnimation {
            running: root.active && SpotifyService.isPlaying && Theme.animEnabled
            onTriggered: art.rotation = (art.rotation + frameTime * 28.0) % 360.0
        }
    }

    // Track metadata
    ColumnLayout {
        Layout.fillWidth: true
        spacing: Math.round(2 * Theme.fontScale)

        StyledText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: SpotifyService.available ? (SpotifyService.title || "Untitled Track") : "Nothing playing"
            font.pixelSize: Theme.menuFontSize
            font.weight: Font.Bold
            elide: Text.ElideRight
            color: Theme.text
        }
        StyledText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: SpotifyService.available ? (SpotifyService.album || "") : "Open Spotify"
            font.pixelSize: Theme.menuFontSizeSmall
            color: Theme.textDim
            elide: Text.ElideRight
            visible: text !== ""
        }
        StyledText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: SpotifyService.available ? (SpotifyService.artist || "") : "MPRIS Ready"
            font.pixelSize: Theme.menuFontSizeSmall
            color: Theme.textFaint
            elide: Text.ElideRight
            visible: text !== ""
        }
    }

    // Playback controls
    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: Math.round(14 * Theme.fontScale)

        CircleIconButton {
            icon: "prev"
            enabled: SpotifyService.canGoPrevious
            onClicked: SpotifyService.previous()
        }
        CircleIconButton {
            icon: SpotifyService.isPlaying ? "pause" : "play"
            size: Math.round(36 * Theme.fontScale)
            enabled: SpotifyService.canTogglePlaying
            onClicked: SpotifyService.togglePlaying()
        }
        CircleIconButton {
            icon: "next"
            enabled: SpotifyService.canGoNext
            onClicked: SpotifyService.next()
        }
    }

    // Compact live Cava equalizer bars
    Row {
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Math.round(4 * Theme.fontScale)
        height: Math.round(20 * Theme.fontScale)
        spacing: Math.round(3 * Theme.fontScale)

        Repeater {
            model: 12
            delegate: Rectangle {
                required property int index
                readonly property var vals: CavaService.bars ?? []
                readonly property real level: (CavaService.active && vals.length > 0)
                    ? Math.max(0.08, Math.min(1, Number(vals[index % vals.length] || 0) / 100)) : 0.14

                width: Math.max(3, Math.round(4 * Theme.fontScale))
                height: Math.max(3, Math.round(parent.height * level))
                anchors.bottom: parent.bottom
                radius: Math.round(width / 2)
                color: SpotifyService.isPlaying ? Theme.accent : Theme.textFaint
            }
        }
    }

    Item { Layout.fillHeight: true }
}
