import QtQuick
import "../services"

// Reusable draggable host frame for any desktop widget on WidgetsEditCanvas.
// Never mutates x/y bindings directly (uses dragX/dragY while dragging) so reactive updates
// from scale, reset, or config.json edits always stay live.
Item {
    id: frame

    property string widgetId: ""
    property string screenName: ""
    property Item canvasItem: null

    signal dragSnapChanged(bool snapH, bool snapV)

    readonly property var widgetData: WidgetService.widgetById(frame.widgetId)
    readonly property string widgetType: widgetData ? String(widgetData.type ?? "") : ""
    readonly property var widgetMeta: WidgetRegistry.meta(frame.widgetType)
    readonly property real widgetScale: widgetData ? Number(widgetData.scale ?? 1.0) : 1.0
    readonly property int pad: WidgetService.framePad
    readonly property real canvasW: canvasItem ? canvasItem.width : 1920
    readonly property real canvasH: canvasItem ? canvasItem.height : 1080

    property bool dragging: false
    property real dragX: 0
    property real dragY: 0
    property real _startMouseX: 0
    property real _startMouseY: 0
    property real _startX: 0
    property real _startY: 0
    property bool _toolsOpen: false

    readonly property bool hovered: frameHover.hovered || dragArea.containsMouse || toolbar.hovered
    readonly property var savedPos: WidgetService.pixelPos(
        widgetData ? widgetData.x : 0.5,
        widgetData ? widgetData.y : 0.14,
        canvasW, canvasH, width, height)

    onHoveredChanged: {
        if (hovered) {
            hideTimer.stop();
            frame._toolsOpen = true;
        } else {
            hideTimer.restart();
        }
    }

    implicitWidth: Math.max(40, Math.ceil((contentLoader.item ? contentLoader.item.implicitWidth : 0) + pad * 2))
    implicitHeight: Math.max(40, Math.ceil((contentLoader.item ? contentLoader.item.implicitHeight : 0) + pad * 2))
    width: implicitWidth
    height: implicitHeight
    x: dragging ? dragX : savedPos.x
    y: dragging ? dragY : savedPos.y
    z: dragging ? 20 : (_toolsOpen ? 10 : 1)
    scale: dragging ? 1.02 : 1.0
    visible: widgetData !== null && contentLoader.status === Loader.Ready

    Behavior on scale { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing } }

    Timer {
        id: hideTimer
        interval: 240
        onTriggered: if (!frame.hovered) frame._toolsOpen = false
    }

    HoverHandler { id: frameHover }

    // Subtle themed highlight frame — invisible at rest, appears cleanly on hover/drag.
    Rectangle {
        anchors.fill: parent
        radius: Theme.menuRadius
        color: frame.dragging ? Qt.alpha(Theme.islandBg, 0.55)
             : frame._toolsOpen ? Qt.alpha(Theme.islandBg, 0.32) : "transparent"
        border.width: frame.dragging || frame._toolsOpen ? Math.max(1, Theme.thinBorderWidth) : 0
        border.color: frame.dragging ? Theme.accent : Qt.alpha(Theme.badgeFill, 0.78)

        Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
        Behavior on border.color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
    }

    // Dynamic widget instance (loaded by type via WidgetRegistry).
    Loader {
        id: contentLoader
        anchors.centerIn: parent
        source: frame.widgetType !== "" ? WidgetRegistry.widgetUrl(frame.widgetType) : ""

        onLoaded: {
            if ("widgetData" in item) item.widgetData = Qt.binding(() => frame.widgetData);
            if ("screenName" in item) item.screenName = Qt.binding(() => frame.screenName);
            if ("widgetScale" in item) item.widgetScale = Qt.binding(() => frame.widgetScale);
            if ("editing" in item) item.editing = true;
        }
        onStatusChanged: {
            if (status === Loader.Error)
                console.warn("[DraggableWidgetFrame] failed to load widget:", frame.widgetType);
        }
    }

    // Drag surface covering the widget while unlocked.
    MouseArea {
        id: dragArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        cursorShape: frame.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

        onPressed: mouse => {
            if (!frame.canvasItem || !frame.widgetData)
                return;
            const pt = dragArea.mapToItem(frame.canvasItem, mouse.x, mouse.y);
            frame._startMouseX = pt.x;
            frame._startMouseY = pt.y;
            frame._startX = frame.savedPos.x;
            frame._startY = frame.savedPos.y;
            frame.dragX = frame.savedPos.x;
            frame.dragY = frame.savedPos.y;
            frame.dragging = true;
        }

        onPositionChanged: mouse => {
            if (!frame.dragging || !frame.canvasItem)
                return;
            const pt = dragArea.mapToItem(frame.canvasItem, mouse.x, mouse.y);
            const minX = WidgetService.screenMargin;
            const minY = WidgetService.topInset;
            const maxX = Math.max(minX, frame.canvasW - frame.width - minX);
            const maxY = Math.max(minY, frame.canvasH - frame.height - minX);

            let nx = Math.max(minX, Math.min(maxX, frame._startX + (pt.x - frame._startMouseX)));
            let ny = Math.max(minY, Math.min(maxY, frame._startY + (pt.y - frame._startMouseY)));

            const shiftHeld = (mouse.modifiers & Qt.ShiftModifier) !== 0;
            const centerX = (frame.canvasW - frame.width) / 2;
            const centerY = minY + (frame.canvasH - minY - minX - frame.height) / 2;
            const snapH = !shiftHeld && Math.abs(nx - centerX) <= 10;
            const snapV = !shiftHeld && Math.abs(ny - centerY) <= 10;
            if (snapH) nx = Math.max(minX, Math.min(maxX, centerX));
            if (snapV) ny = Math.max(minY, Math.min(maxY, centerY));

            frame.dragX = Math.round(nx);
            frame.dragY = Math.round(ny);
            frame.dragSnapChanged(snapH, snapV);
        }

        onReleased: {
            if (!frame.dragging)
                return;
            const norm = WidgetService.normPos(frame.dragX, frame.dragY, frame.canvasW, frame.canvasH,
                                               frame.width, frame.height);
            if (frame.widgetData)
                WidgetService.moveWidget(frame.widgetData.id, norm.x, norm.y);
            frame.dragging = false;
            frame.dragSnapChanged(false, false);
        }

        onCanceled: {
            frame.dragging = false;
            frame.dragSnapChanged(false, false);
        }
    }

    Component.onDestruction: {
        if (!frame.dragging)
            return;
        if (frame.widgetData) {
            const norm = WidgetService.normPos(frame.dragX, frame.dragY, frame.canvasW, frame.canvasH,
                                               frame.width, frame.height);
            WidgetService.moveWidget(frame.widgetData.id, norm.x, norm.y);
        }
        frame.dragging = false;
        frame.dragSnapChanged(false, false);
    }

    WidgetToolbar {
        id: toolbar
        widgetId: frame.widgetId
        label: frame.widgetMeta ? String(frame.widgetMeta.label ?? frame.widgetType) : frame.widgetType
        scaleValue: frame.widgetScale
        minScale: frame.widgetMeta ? (frame.widgetMeta.minScale ?? 0.6) : 0.6
        maxScale: frame.widgetMeta ? (frame.widgetMeta.maxScale ?? 2.0) : 2.0
        canvasWidth: frame.canvasW
        canvasHeight: frame.canvasH
        frameX: frame.x
        frameY: frame.y
        frameWidth: frame.width
        frameHeight: frame.height
        shown: frame._toolsOpen && !frame.dragging
    }
}
