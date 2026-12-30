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
    implicitHeight: Theme.barHeight
    exclusiveZone: Theme.barHeight

    WlrLayershell.namespace: "abricos-bar"
    WlrLayershell.layer: WlrLayer.Top

    component BarDivider: Rectangle {
        implicitWidth: Math.max(1, Math.round(1.5 * Theme.scale))
        implicitHeight: Math.round(Theme.badgeHeight * 0.56)
        radius: implicitWidth / 2
        color: Qt.alpha(Theme.text, 0.26)
        Layout.alignment: Qt.AlignVCenter
    }

    Rectangle {
        id: barBg
        anchors.fill: parent
        color: Theme.barBg

        Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durNormal } }

        // Clicking empty space on the top bar dismisses any open drawer/overlay.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            enabled: PopupService.hasOpen
            onPressed: PopupService.close()
        }

        // Left: Arch button | (Workspaces when tiled) | (System Tray) | (WindowTrigger)
        RowLayout {
            id: leftRow
            anchors.left: parent.left
            anchors.leftMargin: Math.round(10 * Theme.scale)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(8 * Theme.scale)

            ArchButton { id: archBtn; screenName: bar.screenName }
            BarDivider { id: wsDivider; visible: workspaceDots.visible }
            WorkspaceDots {
                id: workspaceDots
                screenName: bar.screenName
                visible: {
                    void MangoService.layoutRev;
                    return !MangoService.isStackingForMonitor(bar.screenName);
                }
            }
            BarDivider { id: trayDivider; visible: trayStrip.visible }
            TrayStrip { id: trayStrip; screenName: bar.screenName; barWindow: bar }
            BarDivider { id: windowDivider; visible: windowTrigger.visible }
        }

        // Active window title stays permanently on the left next to leftRow, clamped against taskbar/rightRow.
        WindowTrigger {
            id: windowTrigger
            anchors.left: leftRow.right
            anchors.leftMargin: Math.round(8 * Theme.scale)
            anchors.verticalCenter: parent.verticalCenter
            screenName: bar.screenName
            maxWidthOverride: {
                const gap = Math.round(8 * Theme.scale);
                const wsPart = workspaceDots.visible
                    ? (gap + wsDivider.implicitWidth + gap + workspaceDots.implicitWidth)
                    : 0;
                const trayPart = trayStrip.visible
                    ? (gap + trayDivider.implicitWidth + gap + trayStrip.implicitWidth)
                    : 0;
                const leftEnd = leftRow.x + archBtn.implicitWidth + wsPart + trayPart + gap + windowDivider.implicitWidth;
                const startX = leftEnd + gap;
                const rightLimit = (DockService.inBar && taskbar.width > 0)
                    ? taskbar.x - Math.round(12 * Theme.scale)
                    : rightRow.x - Math.round(12 * Theme.scale);
                return Math.max(0, Math.round(rightLimit - startX));
            }
            visible: maxWidthOverride >= Math.round(52 * Theme.scale)
        }

        // Center: Frameless app taskbar (pinned + running apps) when Dock mode is "bar"
        TaskbarStrip {
            id: taskbar
            visible: DockService.inBar
            anchors.centerIn: parent
            screenName: bar.screenName
        }

        // Right: Clock/Date | Windows-style Quick Settings icon cluster
        RowLayout {
            id: rightRow
            anchors.right: parent.right
            anchors.rightMargin: Math.round(10 * Theme.scale)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(8 * Theme.scale)

            ClockCluster { screenName: bar.screenName }
            BarDivider {}
            QuickSettingsTrigger { screenName: bar.screenName }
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
