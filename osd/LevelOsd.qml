import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services"
import "../components"

// Click-through overlay meter for volume / brightness.
PanelWindow {
    id: osd

    property Item anchorItem: null
    property var barWindow: null
    property string screenName: ""

    readonly property bool wanted: OsdService.active && OsdService.screenName === osd.screenName
    readonly property string kind: OsdService.kind !== "" ? OsdService.kind : _lastKind
    readonly property real level: kind === "brightness" ? BrightnessService.brightness : AudioService.volume
    readonly property bool muted: kind === "volume" && AudioService.muted
    readonly property string glyph: kind === "brightness" ? "brightness"
                                  : muted || level <= 0 ? "speaker-mute"
                                  : level < 0.35 ? "speaker-low" : "speaker"
    property string _lastKind: "volume"
    property real _anchorCenter: 0

    function _place() {
        const sw = osd.screen ? osd.screen.width : (osd.barWindow ? osd.barWindow.width : 0);
        if (osd.anchorItem && osd.anchorItem.visible && osd.anchorItem.width > 0)
            osd._anchorCenter = osd.anchorItem.mapToItem(null, osd.anchorItem.width / 2, 0).x;
        else if (sw > 0)
            osd._anchorCenter = sw / 2;
    }

    screen: osd.barWindow?.screen ?? null
    anchors.top: !Theme.barAtBottom
    anchors.bottom: Theme.barAtBottom
    anchors.left: true
    margins.top: Theme.barAtBottom ? 0 : Theme.barOuterHeight + Theme.menuGap
    margins.bottom: Theme.barAtBottom ? Theme.barOuterHeight + Theme.menuGap : 0
    margins.left: {
        const sw = osd.screen ? osd.screen.width : (osd.barWindow ? osd.barWindow.width : 0);
        const raw = Math.round(osd._anchorCenter - osd.implicitWidth / 2);
        const maxLeft = sw > 0 ? Math.max(Theme.edgeMargin, sw - osd.implicitWidth - Theme.edgeMargin) : raw;
        return Math.max(Theme.edgeMargin, Math.min(raw, maxLeft));
    }
    implicitWidth: Math.round(240 * Theme.fontScale)
    implicitHeight: Math.round(Theme.menuRowHeight * 1.2)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    visible: false

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-osd"

    signal closed()

    Connections {
        target: OsdService
        function onKindChanged() {
            if (OsdService.kind !== "")
                osd._lastKind = OsdService.kind;
        }
    }

    function _syncWanted() {
        if (osd.wanted) {
            if (OsdService.kind !== "") osd._lastKind = OsdService.kind;
            osd._place();
            closeAnim.stop();
            osd.visible = true;
            if (Theme.animEnabled) openAnim.restart();
            else { openAnim.stop(); card.openProgress = 1; }
        } else {
            openAnim.stop();
            if (Theme.animEnabled && osd.visible) closeAnim.restart();
            else { closeAnim.stop(); card.openProgress = 0; osd.visible = false; osd.closed(); }
        }
    }

    Component.onCompleted: if (osd.wanted) osd._syncWanted()
    onWantedChanged: osd._syncWanted()

    NumberAnimation {
        id: openAnim
        target: card; property: "openProgress"; to: 1
        duration: Theme.durNormal; easing.type: Theme.easing
    }

    NumberAnimation {
        id: closeAnim
        target: card; property: "openProgress"; to: 0
        duration: Theme.durFast; easing.type: Easing.InCubic
        onFinished: {
            if (!osd.wanted) { osd.visible = false; osd.closed(); }
        }
    }

    Rectangle {
        id: card

        property real openProgress: 0

        anchors.fill: parent
        radius: Theme.menuRadius
        color: Theme.menuBg
        border.width: Theme.thinBorderWidth
        border.color: Theme.menuBorder
        opacity: openProgress
        scale: 0.96 + 0.04 * openProgress
        transformOrigin: Theme.barAtBottom ? Item.Bottom : Item.Top
        layer.enabled: openProgress > 0 && openProgress < 1
        transform: Translate { y: (1 - card.openProgress) * (Theme.barAtBottom ? 8 : -8) }


        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.menuPadding
            anchors.rightMargin: Theme.menuPadding
            spacing: Theme.menuSpacing

            ThemedIcon {
                name: osd.glyph
                color: Theme.text
                size: Theme.menuIconSize
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.max(6, Math.min(Math.round(16 * Theme.fontScale), Math.round(Theme.sliderThickness * 0.72 * Theme.fontScale)))
                radius: height / 2
                color: Theme.surfaceHover

                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, osd.level))
                    height: parent.height
                    radius: height / 2
                    color: osd.muted ? Theme.textFaint : Theme.badgeFill

                    Behavior on width {
                        enabled: Theme.animEnabled
                        NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing }
                    }
                }
            }

            StyledText {
                Layout.preferredWidth: Math.ceil(Math.max(widestMuted.advanceWidth, widestPct.advanceWidth))
                horizontalAlignment: Text.AlignRight
                text: osd.muted ? "muted" : Math.round(osd.level * 100) + "%"
                font.weight: Font.Bold
            }
        }

        TextMetrics {
            id: widestMuted
            text: "muted"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.menuFontSize
            font.weight: Font.Bold
        }
        TextMetrics {
            id: widestPct
            text: "100%"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.menuFontSize
            font.weight: Font.Bold
        }
    }
}
