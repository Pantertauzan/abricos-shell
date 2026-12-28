import QtQuick
import "../services"
import "../components"

// Desktop system resource monitor widget: live GPU, CPU, Memory & Storage circular gauges.
// Sizes natively with widgetScale (no GPU transform scale) so arcs, ticks, and text stay sharp.
Item {
    id: root

    // Standard desktop widget contract (injected by DraggableWidgetFrame / LockedWidgetWindow).
    property var widgetData: ({})
    property string screenName: ""
    property real widgetScale: 1.0
    property bool editing: false

    property bool _holding: false
    readonly property real s: Math.max(0.5, root.widgetScale)
    readonly property int scaledWidth: Math.round(430 * Theme.fontScale * root.s)
    readonly property int scaledPad: Math.round(Theme.menuPadding * root.s)

    function _syncHold(on) {
        if (on === root._holding)
            return;
        root._holding = on;
        if (on) SystemStatsService.acquire("all");
        else SystemStatsService.release("all");
    }

    implicitWidth: Math.max(1, panel.width)
    implicitHeight: Math.max(1, panel.implicitHeight)

    Component.onCompleted: root._syncHold(true)
    Component.onDestruction: root._syncHold(false)

    Rectangle {
        id: panel

        width: root.scaledWidth
        implicitHeight: gauges.implicitHeight + root.scaledPad * 2
        height: implicitHeight
        radius: Math.round(Theme.menuRadius * root.s)
        color: Theme.menuBg
        border.width: Theme.thinBorderWidth
        border.color: Theme.menuBorder
        antialiasing: true

        Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durNormal } }

        SystemMonitorGauges {
            id: gauges
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.scaledPad
            active: true
            uiScale: root.s
            compact: false
        }
    }
}
