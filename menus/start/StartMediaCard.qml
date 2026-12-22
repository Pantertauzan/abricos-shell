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
    property bool _acquired: false
    readonly property int artSize: Math.round(112 * Theme.fontScale)
    readonly property int eqBarCount: 12
    readonly property real progress: SpotifyService.length > 0
        ? Math.max(0, Math.min(1, SpotifyService.position / SpotifyService.length)) : 0

    function _syncHold(on) {
        if (on === root._acquired)
            return;
        root._acquired = on;
        if (on) CavaService.acquire();
        else CavaService.release();
    }

    function _barLevel(index, vals) {
        const n = vals ? vals.length : 0;
        if (n <= 0)
            return 0;
        const count = root.eqBarCount;
        const start = Math.floor(index * n / count);
        const end = Math.min(n, Math.max(start + 1, Math.floor((index + 1) * n / count)));
        let sum = 0;
        for (let j = start; j < end; j++) {
            const v = Number(vals[j]);
            if (isFinite(v))
                sum += Math.max(0, Math.min(1, v));
        }
        return sum / Math.max(1, end - start);
    }

    Component.onCompleted: root._syncHold(root.active)
    onActiveChanged: root._syncHold(root.active)
    Component.onDestruction: root._syncHold(false)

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
    Item {
        id: eqStage
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Math.round(4 * Theme.fontScale)
        implicitWidth: eqRow.implicitWidth
        implicitHeight: Math.round(26 * Theme.fontScale)
        Layout.preferredWidth: implicitWidth
        Layout.preferredHeight: implicitHeight

        readonly property int barWidth: Math.max(3, Math.round(4 * Theme.fontScale))
        readonly property int barGap: Math.round(3 * Theme.fontScale)

        Row {
            id: eqRow
            anchors.centerIn: parent
            height: eqStage.height
            spacing: eqStage.barGap

            Repeater {
                model: root.eqBarCount
                delegate: Item {
                    required property int index
                    readonly property real level: {
                        void CavaService.barsRev;
                        if (!CavaService.active)
                            return 0;
                        return root._barLevel(index, CavaService.bars);
                    }
                    readonly property bool hasSignal: CavaService.active && level > 0.03
                    readonly property int barHeight: Math.max(
                        eqStage.barWidth,
                        Math.round(eqStage.barWidth + (eqStage.height - eqStage.barWidth) * level)
                    )

                    width: eqStage.barWidth
                    height: eqStage.height

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: eqStage.barWidth
                        height: parent.barHeight
                        radius: Math.floor(width / 2)
                        antialiasing: true
                        color: parent.hasSignal ? Theme.accent : Theme.textFaint
                        opacity: parent.hasSignal
                            ? Math.min(1.0, 0.5 + 0.5 * parent.level)
                            : (SpotifyService.isPlaying ? 0.42 : 0.32)

                        Behavior on height {
                            enabled: Theme.animEnabled
                            NumberAnimation { duration: 65; easing.type: Easing.OutQuad }
                        }
                        Behavior on opacity {
                            enabled: Theme.animEnabled
                            NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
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

    Item { Layout.fillHeight: true }
}
