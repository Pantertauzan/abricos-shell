import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services"
import "../components"
import "../modules"
import "../menus"
import "../osd"

// Full-width top bar attached directly to the screen edge; hosts the 3 curved drop-down drawers
// (Bar Settings on left, Start Menu centered, Quick Settings on right) plus lazy overlays & OSD.
PanelWindow {
    id: bar

    required property var modelData
    readonly property string screenName: modelData ? modelData.name : ""
    readonly property bool osdWanted: OsdService.active && OsdService.screenName === bar.screenName
    property bool _osdAlive: false

    Component.onCompleted: if (bar.osdWanted) bar._osdAlive = true
    onOsdWantedChanged: {
        if (bar.osdWanted) { osdUnloadGuard.stop(); bar._osdAlive = true; }
        else if (!osdLoader.item || !osdLoader.item.visible) { osdUnloadGuard.stop(); bar._osdAlive = false; }
        else osdUnloadGuard.restart();
    }

    screen: modelData
    color: "transparent"
    anchors { top: !Theme.barAtBottom; bottom: Theme.barAtBottom; left: true; right: true }
    implicitHeight: Theme.barOuterHeight
    exclusiveZone: Theme.barOuterHeight

    WlrLayershell.namespace: "abricos-bar"
    WlrLayershell.layer: WlrLayer.Top

    component BarDivider: Rectangle {
        implicitWidth: Math.max(1, Math.round(1.5 * Theme.scale))
        implicitHeight: Math.round(Theme.badgeHeight * 0.56)
        radius: implicitWidth / 2
        color: Qt.alpha(Theme.text, 0.26)
        Layout.alignment: Qt.AlignVCenter
    }

    component BarIsland: Rectangle {
        property real padX: Math.round(4 * Theme.scale)
        property bool activeHighlight: false
        property bool hoverHighlight: false
        default property alias content: innerRow.data

        implicitWidth: innerRow.implicitWidth + (Theme.floatingBar ? padX * 2 : 0)
        implicitHeight: Theme.floatingBar ? Theme.barHeight : Theme.badgeHeight
        radius: Theme.floatingBar ? Theme.barIslandRadius : 0
        color: !Theme.floatingBar ? "transparent"
             : activeHighlight ? Theme.compositeOver(Theme.barBg, Qt.alpha(Theme.text, 0.16))
             : hoverHighlight ? Theme.compositeOver(Theme.barBg, Qt.alpha(Theme.text, 0.10))
             : Theme.barBg
        border.width: Theme.floatingBar ? Math.max(1, Theme.thinBorderWidth) : 0
        border.color: Theme.islandBorder
        Layout.alignment: Qt.AlignVCenter

        Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }

        Row {
            id: innerRow
            anchors.centerIn: parent
        }
    }

    Rectangle {
        id: barBg
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: Theme.barHeight
        color: Theme.floatingBar ? "transparent" : Theme.barBg

        Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durNormal } }

        // Clicking empty space on the top bar dismisses any open drawer/overlay.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            enabled: PopupService.hasOpen
            onPressed: PopupService.close()
        }

        // Left: Arch button | (Workspaces when tiled) | (System Tray) | (Divider before WindowTrigger when Dock is in bar)
        RowLayout {
            id: leftRow
            anchors.left: parent.left
            anchors.leftMargin: Theme.floatingBar ? Theme.edgeMargin : Math.round(10 * Theme.scale)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(8 * Theme.scale)

            BarIsland {
                id: archIsland
                padX: 0
                activeHighlight: archBtn.active
                hoverHighlight: archBtn.hovered
                ArchButton { id: archBtn; screenName: bar.screenName }
            }
            BarDivider { id: wsDivider; visible: !Theme.floatingBar && wsIsland.visible }
            BarIsland {
                id: wsIsland
                padX: Math.round(6 * Theme.scale)
                visible: {
                    void MangoService.layoutRev;
                    return !MangoService.isStackingForMonitor(bar.screenName);
                }
                WorkspaceDots {
                    id: workspaceDots
                    screenName: bar.screenName
                }
            }
            BarDivider { id: trayDivider; visible: !Theme.floatingBar && trayIsland.visible }
            BarIsland {
                id: trayIsland
                padX: Math.round(6 * Theme.scale)
                visible: TrayService.hasItems
                TrayStrip { id: trayStrip; screenName: bar.screenName; barWindow: bar }
            }
            BarDivider { id: windowDivider; visible: !Theme.floatingBar && DockService.inBar && windowIsland.visible }
        }

        // Active window title: centered when App Dock is in its own island (or off), left next to leftRow when Dock is in bar.
        BarIsland {
            id: windowIsland
            readonly property bool centered: !DockService.inBar
            padX: 0
            activeHighlight: windowTrigger.startOpen
            hoverHighlight: windowTrigger.hovered
            anchors.verticalCenter: parent.verticalCenter
            x: {
                const gap = Math.round(8 * Theme.scale);
                if (centered)
                    return Math.round((barBg.width - width) / 2);
                const wsPart = wsIsland.visible
                    ? (gap + (Theme.floatingBar ? 0 : wsDivider.implicitWidth + gap) + wsIsland.implicitWidth)
                    : 0;
                const trayPart = trayIsland.visible
                    ? (gap + (Theme.floatingBar ? 0 : trayDivider.implicitWidth + gap) + trayIsland.implicitWidth)
                    : 0;
                const winDivPart = Theme.floatingBar ? 0 : (gap + windowDivider.implicitWidth);
                return Math.round(leftRow.x + archIsland.implicitWidth + wsPart + trayPart + winDivPart + gap);
            }
            visible: windowTrigger.maxWidthOverride >= Math.round(52 * Theme.scale)

            WindowTrigger {
                id: windowTrigger
                screenName: bar.screenName
                maxWidthOverride: {
                    const gap = Math.round(8 * Theme.scale);
                    const wsPart = wsIsland.visible
                        ? (gap + (Theme.floatingBar ? 0 : wsDivider.implicitWidth + gap) + wsIsland.implicitWidth)
                        : 0;
                    const trayPart = trayIsland.visible
                        ? (gap + (Theme.floatingBar ? 0 : trayDivider.implicitWidth + gap) + trayIsland.implicitWidth)
                        : 0;
                    const baseLeftEnd = leftRow.x + archIsland.implicitWidth + wsPart + trayPart;
                    if (!DockService.inBar) {
                        const leftBound = baseLeftEnd + Math.round(12 * Theme.scale);
                        const rightBound = rightRow.x - Math.round(12 * Theme.scale);
                        const centerX = barBg.width / 2;
                        const halfRoom = Math.max(0, Math.min(centerX - leftBound, rightBound - centerX));
                        return Math.max(0, Math.round(halfRoom * 2));
                    }
                    const winDivPart = Theme.floatingBar ? 0 : (gap + windowDivider.implicitWidth);
                    const startX = baseLeftEnd + winDivPart + gap;
                    const rightLimit = (taskbarIsland.visible && taskbarIsland.width > 0)
                        ? taskbarIsland.x - Math.round(12 * Theme.scale)
                        : rightRow.x - Math.round(12 * Theme.scale);
                    return Math.max(0, Math.round(rightLimit - startX));
                }
            }
        }

        // Center: Frameless app taskbar (pinned + running apps) when Dock mode is "bar"
        BarIsland {
            id: taskbarIsland
            padX: Math.round(8 * Theme.scale)
            visible: DockService.inBar && DockService.taskbarItems.length > 0
            anchors.centerIn: parent

            TaskbarStrip {
                id: taskbar
                screenName: bar.screenName
            }
        }

        // Right: Clock/Date | Windows-style Quick Settings icon cluster
        RowLayout {
            id: rightRow
            anchors.right: parent.right
            anchors.rightMargin: Theme.floatingBar ? Theme.edgeMargin : Math.round(10 * Theme.scale)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(8 * Theme.scale)

            BarIsland {
                padX: 0
                activeHighlight: clockCluster.active
                hoverHighlight: clockCluster.hovered
                ClockCluster { id: clockCluster; screenName: bar.screenName }
            }
            BarDivider { visible: !Theme.floatingBar }
            BarIsland {
                padX: 0
                activeHighlight: qsTrigger.active
                hoverHighlight: qsTrigger.hovered
                QuickSettingsTrigger { id: qsTrigger; screenName: bar.screenName }
            }
        }
    }

    LazyLoader {
        id: osdLoader
        active: bar._osdAlive
        onActiveChanged: if (!osdLoader.active) PopupService.scheduleGc()

        LevelOsd {
            anchorItem: barBg
            barWindow: bar
            screenName: bar.screenName
            onClosed: {
                osdUnloadGuard.stop();
                Qt.callLater(() => { if (bar && !bar.osdWanted) bar._osdAlive = false; });
            }
        }
    }

    Timer {
        id: osdUnloadGuard
        interval: Theme.durFast + 180
        onTriggered: if (!bar.osdWanted) bar._osdAlive = false
    }

    LazyMenu {
        menuName: "settings"
        screenName: bar.screenName
        keepAlive: true
        prewarm: true
        popup: Component { BarSettingsMenu { menuName: "settings"; screenName: bar.screenName; barWindow: bar } }
    }

    LazyMenu {
        menuName: "start"
        screenName: bar.screenName
        keepAlive: true
        prewarm: true
        popup: Component { StartMenu { menuName: "start"; screenName: bar.screenName; barWindow: bar } }
    }

    LazyMenu {
        menuName: "quickSettings"
        screenName: bar.screenName
        keepAlive: true
        prewarm: true
        popup: Component { QuickSettingsMenu { menuName: "quickSettings"; screenName: bar.screenName; barWindow: bar } }
    }

    LazyMenu {
        menuName: "calendar"
        screenName: bar.screenName
        keepAlive: true
        prewarm: true
        popup: Component { CalendarMenu { menuName: "calendar"; screenName: bar.screenName; barWindow: bar } }
    }

    LazyMenu {
        menuName: "powerOverlay"
        screenName: bar.screenName
        popup: Component { PowerOverlay { menuName: "powerOverlay"; screenName: bar.screenName; barWindow: bar } }
    }

    LazyMenu {
        menuName: "launcher"
        screenName: bar.screenName
        popup: Component { LauncherMenu { menuName: "launcher"; screenName: bar.screenName; barWindow: bar } }
    }

    LazyMenu {
        menuName: "clipboard"
        screenName: bar.screenName
        keepAlive: true
        prewarm: true
        popup: Component { ClipboardMenu { menuName: "clipboard"; screenName: bar.screenName; barWindow: bar } }
    }

    LazyLoader {
        active: PopupService.hasOpen && PopupService.activeScreen !== "" && PopupService.activeScreen !== bar.screenName
        onActiveChanged: if (!active) PopupService.scheduleGc()

        ScreenClickCatcher {
            targetScreen: bar.modelData
            screenName: bar.screenName
        }
    }
}
