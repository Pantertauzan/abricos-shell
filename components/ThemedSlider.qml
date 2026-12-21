import QtQuick
import QtQuick.Layouts
import "../services"

// Controlled horizontal slider. It never writes `value` itself: bind `value` to your
// source of truth and update that source in `onMoved`. Scroll wheel nudges by `stepSize`.
Item {
    id: root

    property real from: 0
    property real to: 1
    property real value: 0
    property real stepSize: 0                  // 0 = continuous
    property color fillColor: Theme.badgeFill
    property bool wheelEnabled: false          // off by default so scrolling pages never hijacks sliders
    readonly property bool pressed: mouse.pressed
    readonly property real shownValue: mouse.pressed ? dragValue : value
    property real dragValue: value

    signal moved(real value)                   // live, while dragging / scrolling
    signal released(real value)                // once, when the drag ends

    implicitHeight: Math.round(24 * Theme.fontScale)
    implicitWidth: 160
    Layout.fillWidth: true
    opacity: enabled ? 1.0 : 0.4

    readonly property real ratio: to > from ? Math.max(0, Math.min(1, (shownValue - from) / (to - from))) : 0
    readonly property real handleSize: height
    readonly property real trackHeight: Math.max(4, Math.min(handleSize, Math.round(Theme.sliderThickness * Theme.fontScale)))
    readonly property real _trackInset: (handleSize - trackHeight) / 2

    property real _wheelAcc: 0

    function snap(v) {
        let r = Math.max(from, Math.min(to, v));
        if (stepSize > 0)
            r = from + Math.round((r - from) / stepSize) * stepSize;
        return Math.max(from, Math.min(to, r));
    }

    function valueAt(x) {
        const usable = width - handleSize;
        const t = usable > 0 ? (x - handleSize / 2) / usable : 0;
        return snap(from + Math.max(0, Math.min(1, t)) * (to - from));
    }

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        x: root._trackInset
        width: Math.max(0, root.width - root._trackInset * 2)
        height: root.trackHeight
        radius: height / 2
        color: Theme.surfaceHover

        Rectangle {
            x: 0
            width: Math.max(0, Math.min(track.width, handle.x + root.trackHeight))
            height: track.height
            radius: track.radius
            color: root.fillColor
        }
    }

    Rectangle {
        id: handle
        width: root.handleSize
        height: root.handleSize
        radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: (root.width - root.handleSize) * root.ratio
        color: Theme.sliderKnob
        border.width: 2
        border.color: root.fillColor
        scale: mouse.pressed ? 1.12 : mouse.containsMouse ? 1.05 : 1.0

        Behavior on x {
            enabled: !mouse.pressed && Theme.animEnabled
            NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing }
        }
        Behavior on scale {
            enabled: Theme.animEnabled
            NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        preventStealing: true

        onPressed: event => {
            event.accepted = true;
            root.dragValue = root.valueAt(event.x);
            root.moved(root.dragValue);
        }
        onPositionChanged: event => {
            if (!pressed) return;
            const v = root.valueAt(event.x);
            if (v !== root.dragValue) {
                root.dragValue = v;
                root.moved(v);
            }
        }
        onReleased: root.released(root.dragValue)
        onCanceled: root.released(root.dragValue)
        onWheel: event => {
            if (!root.wheelEnabled || event.angleDelta.y === 0) {
                event.accepted = false;
                return;
            }
            root._wheelAcc += event.angleDelta.y;
            const steps = Math.trunc(root._wheelAcc / 120);
            if (steps === 0) return;
            root._wheelAcc -= steps * 120;
            const step = root.stepSize > 0 ? root.stepSize : (root.to - root.from) / 20;
            const v = root.snap(root.value + steps * step);
            root.moved(v);
            root.released(v);
        }
    }
}
