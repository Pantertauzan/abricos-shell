import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"

// Per-screen unlocked drag canvas on WlrLayer.Bottom (above wallpaper, below every normal window).
// Pure scene-graph positioning gives smooth native-refresh dragging without Wayland configure
// jitter, plus subtle magnetic center-alignment snap lines while dragging.
PanelWindow {
    id: win

    property var targetScreen: null
    readonly property string screenName: targetScreen ? targetScreen.name : ""

    property bool snapH: false
    property bool snapV: false

    screen: win.targetScreen
    visible: win.targetScreen !== null
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "abricos-widgets-edit"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Item {
        id: canvas
        anchors.fill: parent

        // Vertical center alignment guide (visible only when snapping horizontally while dragging).
        Rectangle {
            visible: win.snapH
            x: Math.round(canvas.width / 2)
            y: WidgetService.topInset
            width: 1
            height: Math.max(0, canvas.height - WidgetService.topInset - WidgetService.screenMargin)
            color: Qt.alpha(Theme.badgeFill, 0.75)
            z: 50
        }

        // Horizontal center alignment guide (visible only when snapping vertically while dragging).
        Rectangle {
            visible: win.snapV
            x: WidgetService.screenMargin
            y: Math.round(WidgetService.topInset + (canvas.height - WidgetService.topInset - WidgetService.screenMargin) / 2)
            width: Math.max(0, canvas.width - WidgetService.screenMargin * 2)
            height: 1
            color: Qt.alpha(Theme.badgeFill, 0.75)
            z: 50
        }

        Repeater {
            model: WidgetService.idsForScreen(win.screenName)

            delegate: DraggableWidgetFrame {
                required property var modelData
                widgetId: String(modelData)
                screenName: win.screenName
                canvasItem: canvas
                onDragSnapChanged: (h, v) => {
                    win.snapH = h;
                    win.snapV = v;
                }
            }
        }
    }
}
