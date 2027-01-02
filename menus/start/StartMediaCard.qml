import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../../services"
import "../../components"

// Compact single-row Media Bento card for the Start Menu Dashboard:
// circular rotating album art with progress ring, track info, inline Cava bars, and transport controls.
MenuCard {
    id: root

    property bool active: true
    property bool _acquired: false
    readonly property int artSize: Math.round(38 * Theme.fontScale)
    readonly property int eqBarCount: 8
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

    pad: Math.round(Theme.menuPadding * 0.65)
    spacing: 0
    implicitHeight: Math.max(Math.round(62 * Theme.fontScale), root.artSize + 6 + root.pad * 2)

    // Subtle album-art ambient tint behind the single-row media controls (lazy-loaded to avoid idle FBO)
    backdrop: [
        Loader {
            anchors.fill: parent
            active: root.active && SpotifyService.available && (SpotifyService.artUrl || "") !== ""
            sourceComponent: ClippingRectangle {
                visible: bgArt.status === Image.Ready
                anchors.fill: parent
                topLeftRadius: root.topLeftRadius
                topRightRadius: root.topRightRadius
                bottomLeftRadius: root.bottomLeftRadius
                bottomRightRadius: root.bottomRightRadius
                color: "transparent"

                Image {
                    id: bgArt
                    anchors.fill: parent
                    source: SpotifyService.artUrl || ""
                    sourceSize: Qt.size(160, 160)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    smooth: true
                    opacity: 0.16
                }
                Rectangle {
                    anchors.fill: parent
                    color: Qt.alpha(Theme.cardBg, 0.35)
                }
            }
        }
    ]

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: Math.round(10 * Theme.fontScale)

        // Left: compact circular album art + progress arc ring
        Item {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: root.artSize + 6
            implicitHeight: implicitWidth

            Canvas {
                id: ring
                anchors.fill: parent
                renderStrategy: Canvas.Cooperative
                property real frac: root.progress
                onFracChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                Component.onCompleted: requestPaint()

                Connections {
                    target: Theme
                    function onAccentChanged() { ring.requestPaint(); }
                    function onTextChanged() { ring.requestPaint(); }
                }

                onPaint: {
                    const ctx = getContext("2d");
                    const cx = width / 2, cy = height / 2;
                    const r = Math.max(1, Math.min(cx, cy) - 2);
                    ctx.reset();
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, 0, Math.PI * 2);
                    ctx.strokeStyle = Qt.alpha(Theme.text, 0.16);
                    ctx.lineWidth = 2;
                    ctx.stroke();

                    if (frac > 0.005) {
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * frac);
                        ctx.strokeStyle = Theme.accent;
                        ctx.lineWidth = 2;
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
                    size: Math.round(root.artSize * 0.5)
                    color: Theme.textFaint
                }

                Image {
                    id: art
                    anchors.fill: parent
                    visible: status === Image.Ready
                    source: root.active ? (SpotifyService.artUrl || "") : ""
                    sourceSize: Qt.size(root.artSize * 2, root.artSize * 2)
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

        // Center-left: track title + artist/status
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 1

            StyledText {
                Layout.fillWidth: true
                text: SpotifyService.available ? (SpotifyService.title || "Untitled Track") : "Nothing playing"
                font.pixelSize: Theme.menuFontSize
                font.weight: Font.Bold
                elide: Text.ElideRight
                color: Theme.text
            }

            StyledText {
                Layout.fillWidth: true
                text: SpotifyService.available
                    ? (SpotifyService.artist || SpotifyService.album || "")
                    : "Open Spotify"
                font.pixelSize: Theme.menuFontSizeSmall
                color: Theme.textDim
                elide: Text.ElideRight
            }
        }

        // Center-right: compact inline Cava equalizer
        Item {
            id: eqStage
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: eqRow.implicitWidth
            implicitHeight: Math.round(22 * Theme.fontScale)
            Layout.preferredWidth: implicitWidth
            Layout.preferredHeight: implicitHeight

            readonly property int barWidth: Math.max(2, Math.round(3 * Theme.fontScale))
            readonly property int barGap: Math.max(2, Math.round(2 * Theme.fontScale))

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

        // Right: playback controls
        RowLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: Math.round(6 * Theme.fontScale)

            CircleIconButton {
                icon: "prev"
                size: Math.round(24 * Theme.fontScale)
                iconSize: Math.round(12 * Theme.fontScale)
                enabled: SpotifyService.canGoPrevious
                onClicked: SpotifyService.previous()
            }
            CookiePlayButton {
                active: root.active
                playing: SpotifyService.isPlaying
                size: Math.round(34 * Theme.fontScale)
                iconSize: Math.round(14 * Theme.fontScale)
                fillColor: Theme.badgeFill
                fgColor: Theme.badgeFg
                enabled: SpotifyService.canTogglePlaying
                onClicked: SpotifyService.togglePlaying()
            }
            CircleIconButton {
                icon: "next"
                size: Math.round(24 * Theme.fontScale)
                iconSize: Math.round(12 * Theme.fontScale)
                enabled: SpotifyService.canGoNext
                onClicked: SpotifyService.next()
            }
        }
    }
}
