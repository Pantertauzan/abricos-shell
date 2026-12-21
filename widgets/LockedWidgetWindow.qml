import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"

// Minimal locked-mode window for a single desktop widget.
// Sized tightly to the widget itself (minimal VRAM, no full-screen damage) and uses the exact
// same framePad & WidgetService.pixelPos math as DraggableWidgetFrame so lock/unlock never shifts.
PanelWindow {
    id: win

    property string widgetId: ""
    property var targetScreen: null

    readonly property var widgetData: WidgetService.widgetById(win.widgetId)
    readonly property string widgetType: widgetData ? String(widgetData.type ?? "") : ""
    readonly property var widgetMeta: WidgetRegistry.meta(win.widgetType)
    readonly property bool interactive: Boolean(widgetMeta && widgetMeta.interactive)
    readonly property bool frosted: Boolean(widgetMeta && widgetMeta.frosted)
    readonly property real widgetScale: widgetData ? Number(widgetData.scale ?? 1.0) : 1.0
    readonly property string screenName: targetScreen ? targetScreen.name : ""
    readonly property real screenW: targetScreen ? targetScreen.width : 1920
    readonly property real screenH: targetScreen ? targetScreen.height : 1080
    readonly property int pad: WidgetService.framePad
    readonly property int boxW: Math.max(40, Math.ceil((contentLoader.item ? contentLoader.item.implicitWidth : 0) + pad * 2))
    readonly property int boxH: Math.max(40, Math.ceil((contentLoader.item ? contentLoader.item.implicitHeight : 0) + pad * 2))
    readonly property var pos: WidgetService.pixelPos(
        widgetData ? widgetData.x : 0.5,
        widgetData ? widgetData.y : 0.14,
        screenW, screenH, boxW, boxH)

    screen: win.targetScreen
    visible: win.widgetData !== null && contentLoader.status === Loader.Ready
    anchors.top: true
    anchors.left: true
    margins.left: win.pos.x
    margins.top: win.pos.y
    implicitWidth: win.boxW
    implicitHeight: win.boxH
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: win.interactive ? contentRegion : emptyMask

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "abricos-widget"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    BackgroundEffect.blurRegion: win.frosted && Theme.menuFrosted && win.visible ? contentRegion : null

    Region { id: emptyMask }
    Region { id: contentRegion; item: contentLoader }

    Loader {
        id: contentLoader
        anchors.centerIn: parent
        source: win.widgetType !== "" ? WidgetRegistry.widgetUrl(win.widgetType) : ""

        onLoaded: {
            if ("widgetData" in item) item.widgetData = Qt.binding(() => win.widgetData);
            if ("screenName" in item) item.screenName = Qt.binding(() => win.screenName);
            if ("widgetScale" in item) item.widgetScale = Qt.binding(() => win.widgetScale);
            if ("editing" in item) item.editing = false;
        }
        onStatusChanged: {
            if (status === Loader.Error)
                console.warn("[LockedWidgetWindow] failed to load widget:", win.widgetType);
        }
    }
}
