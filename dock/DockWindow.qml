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
    readonly property int pillW: Math.min(DockService.pillWidth, win.maxPillWidth)
    readonly property int pillH: DockService.pillHeight
    readonly property int earR: Math.min(Math.max(24, Math.round(win.pillH * 0.58)), Math.max(Theme.earRadius + 12, 30))
    readonly property int dockRadius: Math.max(Theme.drawerRadius, 20)
    readonly property int sidePad: earR + Math.round(56 * Theme.fontScale)
    readonly property int topClearance: Math.round(44 * Theme.fontScale)
    readonly property int slideOffset: Math.max(40, DockService.pillHeight + 12)
    readonly property int maxPillWidth: targetScreen ? Math.max(80, targetScreen.width - 120) : DockService.pillWidth

    property real openProgress: win.shown ? 1 : 0

    screen: win.targetScreen
    anchors.top: Theme.barAtBottom
    anchors.bottom: !Theme.barAtBottom
    margins.top: Theme.barAtBottom ? Theme.floatingGap : 0
    margins.bottom: !Theme.barAtBottom ? Theme.floatingGap : 0
    implicitWidth: {
        const raw = Math.max(80, win.pillW + win.sidePad * 2);
        return targetScreen ? Math.min(targetScreen.width, raw) : raw;
    }
    implicitHeight: Math.max(48, win.pillH + win.topClearance)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: false

    mask: Region {
        x: win.shown ? Math.round((win.width - win.pillW) / 2) : 0
        y: win.shown ? (Theme.barAtBottom ? 0 : Math.max(0, win.height - win.pillH)) : 0
        width: win.shown ? win.pillW : 0
        height: win.shown ? win.pillH : 0
    }

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "abricos-dock"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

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

    Component.onCompleted: win._syncShown()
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
        anchors.top: Theme.barAtBottom ? parent.top : undefined
        anchors.bottom: Theme.barAtBottom ? undefined : parent.bottom
        width: win.pillW
        height: win.pillH
        opacity: 1
        transform: Translate { y: (1 - win.openProgress) * (Theme.barAtBottom ? -win.slideOffset : win.slideOffset) }

        // Left concave ear (sits cleanly outside pill with zero alpha overlap)
        ConcaveCorner {
            visible: !Theme.floatingDrawers && win.earR > 0
            corner: Theme.barAtBottom ? "top-right" : "bottom-right"
            radius: win.earR
            fillColor: pill.color
            x: -width
            y: Theme.barAtBottom ? 0 : (parent.height - height)
        }

        // Right concave ear (sits cleanly outside pill with zero alpha overlap)
        ConcaveCorner {
            visible: !Theme.floatingDrawers && win.earR > 0
            corner: Theme.barAtBottom ? "top-left" : "bottom-left"
            radius: win.earR
            fillColor: pill.color
            x: pill.width
            y: Theme.barAtBottom ? 0 : (parent.height - height)
        }

        Rectangle {
            id: pill
            anchors.fill: parent
            topLeftRadius: (Theme.floatingDrawers || !Theme.barAtBottom) ? win.dockRadius : 0
            topRightRadius: (Theme.floatingDrawers || !Theme.barAtBottom) ? win.dockRadius : 0
            bottomLeftRadius: (Theme.floatingDrawers || Theme.barAtBottom) ? win.dockRadius : 0
            bottomRightRadius: (Theme.floatingDrawers || Theme.barAtBottom) ? win.dockRadius : 0
            color: Theme.drawerBg
            border.width: Theme.floatingDrawers ? Math.max(1, Theme.thinBorderWidth) : 0
            border.color: Theme.menuBorder

            Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durNormal } }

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
