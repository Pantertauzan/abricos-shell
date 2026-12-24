import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"

// Lightweight click-outside catcher mounted lazily on OTHER screens while a drawer is open.
PanelWindow {
    id: win

    property var targetScreen: null
    property string screenName: ""
    readonly property bool _dockCutout: win.screenName !== "" && DockService.shownOnScreen(win.screenName)

    screen: win.targetScreen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "abricos-catcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {
        item: catcher
        Region {
            x: win._dockCutout ? Math.round((win.width - DockService.pillWidth) / 2) - 4 : 0
            y: win._dockCutout ? (Theme.barAtBottom ? 0 : Math.max(0, Math.round(win.height - DockService.pillHeight) - 4)) : 0
            width: win._dockCutout ? DockService.pillWidth + 8 : 0
            height: win._dockCutout ? DockService.pillHeight + 8 : 0
            intersection: Intersection.Subtract
        }
    }

    Item {
        id: catcher
        anchors.fill: parent
        anchors.topMargin: Theme.barAtBottom ? 0 : Theme.barHeight
        anchors.bottomMargin: Theme.barAtBottom ? Theme.barHeight : 0

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: PopupService.close()
        }
    }
}
