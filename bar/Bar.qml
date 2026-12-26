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

    Rectangle {
        id: barBg
        anchors.fill: parent
        color: Theme.barBg
        readonly property bool besideTaskbar: DockService.inBar && DockService.taskbarItems.length > 0

        Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durNormal } }

        // Clicking empty space on the top bar dismisses any open drawer/overlay.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            enabled: PopupService.hasOpen
            onPressed: PopupService.close()
        }

        // Left: Arch button (Bar Settings) + Workspace dots + System Tray
        RowLayout {
            id: leftRow
            anchors.left: parent.left
            anchors.leftMargin: Math.round(10 * Theme.scale)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(8 * Theme.scale)

            ArchButton { screenName: bar.screenName }
            WorkspaceDots { screenName: bar.screenName }
            TrayStrip { screenName: bar.screenName; barWindow: bar }
        }

        // Active window title / Desktop (Start Menu trigger); shifts left of the taskbar when Dock is In Bar.
        WindowTrigger {
            id: windowTrigger
            centered: !barBg.besideTaskbar
            anchors.verticalCenter: parent.verticalCenter
            anchors.horizontalCenter: barBg.besideTaskbar ? undefined : parent.horizontalCenter
            anchors.right: barBg.besideTaskbar ? taskbar.left : undefined
            anchors.rightMargin: barBg.besideTaskbar ? Math.round(10 * Theme.scale) : 0
            screenName: bar.screenName
            maxWidthOverride: barBg.besideTaskbar
                ? Math.max(0, Math.round(taskbar.x - (leftRow.x + leftRow.width + Math.round(22 * Theme.scale))))
                : Math.max(0, Math.round(barBg.width - 2 * Math.max(leftRow.x + leftRow.width, barBg.width - rightRow.x) - Math.round(24 * Theme.scale)))
            visible: maxWidthOverride >= Math.round(52 * Theme.scale)
        }

        // Center: Frameless app taskbar (pinned + running apps) when Dock mode is "bar"
        TaskbarStrip {
            id: taskbar
            visible: DockService.inBar
            anchors.centerIn: parent
            screenName: bar.screenName
        }

        // Right: Clock/Date + Windows-style Quick Settings icon cluster
        RowLayout {
            id: rightRow
            anchors.right: parent.right
            anchors.rightMargin: Math.round(10 * Theme.scale)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(8 * Theme.scale)

            ClockCluster { screenName: bar.screenName }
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
