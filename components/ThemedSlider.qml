import QtQuick
import QtQuick.Layouts
import "../services"

// Controlled horizontal M3 Expressive slider with cutout gap and vertical capsule thumb.
// Supports two visual modes:
//   - standard (`barMode: false`): Settings rows & media scrubbers
//   - chunky Quick Settings bar (`barMode: true`): tall rounded bar with embedded icon & readout
Item {
    id: root

    property real from: 0
    property real to: 1
    property real value: 0
    property real stepSize: 0                  // 0 = continuous
    property color fillColor: Theme.badgeFill
    property bool wheelEnabled: false          // off by default so scrolling pages never hijacks sliders
    property bool barMode: false
    property string icon: ""
    property color iconColor: Theme.text
    property bool iconClickable: false
    property string valueText: ""
    readonly property bool pressed: mouse.pressed
    readonly property real shownValue: mouse.pressed ? dragValue : value
    property real dragValue: value

    signal moved(real value)                   // live, while dragging / scrolling
    signal released(real value)                // once, when the drag ends
    signal iconClicked()

    implicitHeight: root.barMode ? Math.round(38 * Theme.fontScale) : Math.round(26 * Theme.fontScale)
    implicitWidth: 160
    Layout.fillWidth: true
    opacity: enabled ? 1.0 : 0.4

    readonly property real ratio: to > from ? Math.max(0, Math.min(1, (shownValue - from) / (to - from))) : 0
    readonly property real thumbW: Math.round((mouse.pressed ? 5 : 4) * Theme.fontScale)
    readonly property real thumbH: Math.round(22 * Theme.fontScale)
    readonly property real gap: Math.round((root.barMode ? 4.5 : 4) * Theme.fontScale)
    readonly property real trackH: root.barMode
        ? root.height
        : Math.max(8, Math.min(Math.round(12 * Theme.fontScale), Math.round(Theme.sliderThickness * 0.55 * Theme.fontScale)))
    readonly property real barR: root.barMode
        ? Math.min(Math.round(root.height / 2), Math.max(12, Math.min(18, Theme.menuRadius)))
        : Math.round(trackH / 2)
    readonly property real innerR: root.barMode ? Math.round(4 * Theme.fontScale) : 2
    readonly property real _edgePad: root.thumbW / 2 + 1
    readonly property real thumbX: root._edgePad + Math.max(0, root.width - root._edgePad * 2) * root.ratio
    readonly property real _iconHitW: (root.barMode && root.icon !== "" && root.iconClickable)
        ? Math.round(36 * Theme.fontScale) : 0

    property real _wheelAcc: 0
    property real _animX: root.thumbX
    property bool _ready: false

    Component.onCompleted: {
        root._animX = root.thumbX;
        Qt.callLater(() => { if (root) root._ready = true; });
    }
    onThumbXChanged: {
        if (!root._ready || mouse.pressed || !Theme.animEnabled) {
            xAnim.stop();
            root._animX = root.thumbX;
        } else {
            xAnim.to = root.thumbX;
            xAnim.restart();
        }
    }

    NumberAnimation {
        id: xAnim
        target: root
        property: "_animX"
        duration: Theme.durFast
        easing.type: Theme.easing
    }

    readonly property real _cx: mouse.pressed ? root.thumbX : root._animX
    readonly property real _activeW: Math.max(0, root._cx - root.thumbW / 2 - root.gap)
    readonly property real _inactiveX: Math.min(root.width, root._cx + root.thumbW / 2 + root.gap)
    readonly property real _inactiveW: Math.max(0, root.width - root._inactiveX)

    function snap(v) {
        let r = Math.max(from, Math.min(to, v));
        if (stepSize > 0)
            r = from + Math.round((r - from) / stepSize) * stepSize;
        return Math.max(from, Math.min(to, r));
    }

    function valueAt(x) {
        const usable = Math.max(1, root.width - root._edgePad * 2);
        const t = (x - root._edgePad) / usable;
        return snap(from + Math.max(0, Math.min(1, t)) * (to - from));
    }

    // Active left segment
    Rectangle {
        id: activeTrack
        x: 0
        anchors.verticalCenter: parent.verticalCenter
        width: root._activeW
        height: root.trackH
        visible: width > 0.5
        topLeftRadius: Math.min(root.barR, width / 2)
        bottomLeftRadius: Math.min(root.barR, width / 2)
        topRightRadius: Math.min(root.innerR, width / 2)
        bottomRightRadius: Math.min(root.innerR, width / 2)
        color: root.fillColor

        Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
    }

    // Inactive right segment
    Rectangle {
        id: inactiveTrack
        x: root._inactiveX
        anchors.verticalCenter: parent.verticalCenter
        width: root._inactiveW
        height: root.trackH
        visible: width > 0.5
        topLeftRadius: Math.min(root.innerR, width / 2)
        bottomLeftRadius: Math.min(root.innerR, width / 2)
        topRightRadius: Math.min(root.barR, width / 2)
        bottomRightRadius: Math.min(root.barR, width / 2)
        color: root.barMode ? Theme.surface : Theme.surfaceHover

        // Subtle M3 Expressive end-stop dot on standard sliders
        Rectangle {
            visible: !root.barMode && parent.width > Math.round(10 * Theme.fontScale)
            anchors.right: parent.right
            anchors.rightMargin: Math.max(2, Math.round((parent.height - height) / 2))
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(3, Math.round(3 * Theme.fontScale))
            height: width
            radius: width / 2
            color: root.fillColor
            opacity: 0.6
        }
    }

    // Embedded icon for chunky Quick Settings bars
    ThemedIcon {
        id: barIcon
        visible: root.barMode && root.icon !== ""
        anchors.left: parent.left
        anchors.leftMargin: Math.round(12 * Theme.fontScale)
        anchors.verticalCenter: parent.verticalCenter
        name: root.icon
        size: Math.round(18 * Theme.fontScale)
        color: root._activeW > (x + width / 2) ? Theme.contrastOn(root.fillColor) : root.iconColor
        z: 2
    }

    // Embedded percentage/value readout for chunky Quick Settings bars
    StyledText {
        id: barReadout
        visible: root.barMode && root.valueText !== ""
        anchors.right: parent.right
        anchors.rightMargin: Math.round(12 * Theme.fontScale)
        anchors.verticalCenter: parent.verticalCenter
        text: root.valueText
        font.pixelSize: Theme.menuFontSizeSmall
        font.weight: Font.Bold
        color: root._activeW > (x + width / 2) ? Theme.contrastOn(root.fillColor) : Theme.textDim
        z: 2
    }

    // Expressive vertical capsule thumb sitting inside the cutout gap
    Rectangle {
        id: handle
        width: root.thumbW
        height: root.thumbH
        radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: Math.round(root._cx - width / 2)
        color: root.fillColor
        z: 3

        Behavior on width { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing } }
        Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        property bool _iconPressed: false

        onPressed: event => {
            event.accepted = true;
            if (root._iconHitW > 0 && event.x <= root._iconHitW) {
                _iconPressed = true;
                return;
            }
            _iconPressed = false;
            root.dragValue = root.valueAt(event.x);
            root.moved(root.dragValue);
        }
        onPositionChanged: event => {
            if (!pressed || _iconPressed) return;
            const v = root.valueAt(event.x);
            if (v !== root.dragValue) {
                root.dragValue = v;
                root.moved(v);
            }
        }
        onReleased: {
            if (_iconPressed) {
                _iconPressed = false;
                if (mouse.containsMouse && mouse.mouseX <= root._iconHitW)
                    root.iconClicked();
                return;
            }
            root.released(root.dragValue);
        }
        onCanceled: {
            if (_iconPressed) {
                _iconPressed = false;
                return;
            }
            root.released(root.dragValue);
        }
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
