import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"
import "../components"

// Bottom-flush curved-ear App Dock matching Images 1–3.
// Follows Hidden (off), Smart (start / empty desktop), and Always (always) visibility rules.
PanelWindow {
    id: win

    property var targetScreen: null

    readonly property string screenName: targetScreen ? targetScreen.name : ""
    readonly property bool shown: DockService.shownOnScreen(win.screenName)
    readonly property int earR: Math.max(Theme.earRadius, 14)
    readonly property int dockRadius: Math.max(Theme.drawerRadius, 20)
    readonly property int sidePad: earR + Math.round(56 * Theme.fontScale)
    readonly property int topClearance: Math.round(44 * Theme.fontScale)
    readonly property int slideOffset: Math.max(40, DockService.pillHeight + 12)
    readonly property int maxPillWidth: targetScreen ? Math.max(80, targetScreen.width - earR * 2 - 16) : DockService.pillWidth

    property real openProgress: win.shown ? 1 : 0

    screen: win.targetScreen
    anchors.bottom: true
    margins.bottom: 0
    implicitWidth: {
        const raw = Math.max(80, pill.implicitWidth + win.sidePad * 2);
        return targetScreen ? Math.min(targetScreen.width, raw) : raw;
    }
    implicitHeight: Math.max(48, pill.implicitHeight + win.topClearance)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: win.shown

    mask: Region { item: win.shown ? pill : null }

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "abricos-dock"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    BackgroundEffect.blurRegion: Theme.menuFrosted && win.visible && win.openProgress > 0.05 ? blurRegion : null

    Region { id: blurRegion; item: pill }

    function _syncShown() {
        if (win.shown) {
            closeAnim.stop();
            win.visible = true;
            if (Theme.animEnabled && win.openProgress < 1) openAnim.restart();
            else { openAnim.stop(); win.openProgress = 1; }
        } else {
            openAnim.stop();
            if (Theme.animEnabled && win.visible) closeAnim.restart();
            else { closeAnim.stop(); win.openProgress = 0; win.visible = false; }
        }
    }

    onShownChanged: win._syncShown()

    NumberAnimation {
        id: openAnim; target: win; property: "openProgress"; to: 1
        duration: Theme.durNormal; easing.type: Theme.easing
    }

    NumberAnimation {
        id: closeAnim; target: win; property: "openProgress"; to: 0
        duration: Theme.durFast; easing.type: Easing.InCubic
        onFinished: if (!win.shown) win.visible = false
    }

    Item {
        id: dockWrap
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: pill.width
        height: pill.height
        opacity: Math.min(1, win.openProgress * 2.0)
        transform: Translate { y: (1 - win.openProgress) * win.slideOffset }

        // Left bottom concave ear (sits cleanly outside pill with zero alpha overlap)
        ConcaveCorner {
            corner: "bottom-right"
            radius: win.earR
            fillColor: pill.color
            x: -width
            anchors.bottom: parent.bottom
        }

        // Right bottom concave ear (sits cleanly outside pill with zero alpha overlap)
        ConcaveCorner {
            corner: "bottom-left"
            radius: win.earR
            fillColor: pill.color
            x: pill.width
            anchors.bottom: parent.bottom
        }

        Rectangle {
            id: pill
            anchors.fill: parent
            implicitWidth: Math.min(DockService.pillWidth, win.maxPillWidth)
            implicitHeight: DockService.pillHeight
            topLeftRadius: win.dockRadius
            topRightRadius: win.dockRadius
            bottomLeftRadius: 0
            bottomRightRadius: 0
            color: Theme.drawerBg

            Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durNormal } }

            FrostSheen { strength: Theme.menuFrostStrength }

            Row {
                id: itemsRow
                anchors.centerIn: parent
                spacing: DockService.tileGap

                Repeater {
                    model: DockService.entries

                    delegate: DockItem {
                        required property var modelData
                        entry: modelData
                        tileSize: DockService.tileSize
                        windowVisible: win.visible
                    }
                }
            }
        }
    }
}
