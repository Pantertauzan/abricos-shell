import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"

// Lightweight click-outside catcher mounted lazily on OTHER screens while a drawer is open.
PanelWindow {
    id: win

    property var targetScreen: null
    property string screenName: ""

    screen: win.targetScreen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "abricos-catcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {
        item: catcher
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
