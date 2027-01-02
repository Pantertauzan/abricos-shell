import QtQuick
import "../services"

// Material 3 Expressive scalloped "cookie" play/pause button:
// morphs smoothly between a 10-lobe scalloped shape (playing) and a crisp circle (paused).
// Uses GPU rotation on the Canvas item instead of per-frame Canvas repaints to avoid RAM/CPU churn.
Item {
    id: root

    property bool active: true
    property bool playing: false
    property real size: Math.round(44 * Theme.fontScale)
    property real iconSize: Math.round(18 * Theme.fontScale)
    property color fillColor: Theme.badgeFill
    property color fgColor: Theme.badgeFg

    signal clicked()

    property real amp: root.playing ? 0.085 : 0.0

    implicitWidth: root.size
    implicitHeight: root.size
    opacity: root.enabled ? 1.0 : 0.45
    scale: btnArea.pressed ? 0.91 : btnArea.containsMouse ? 1.05 : 1.0

    Behavior on amp {
        enabled: root.active && Theme.animEnabled
        NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing }
    }
    Behavior on scale {
        enabled: Theme.animEnabled
        NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing }
    }

    Canvas {
        id: cookie
        anchors.fill: parent
        antialiasing: true
        renderStrategy: Canvas.Cooperative
        transformOrigin: Item.Center

        RotationAnimation on rotation {
            running: root.active && root.visible && root.playing && Theme.animEnabled
            from: cookie.rotation
            to: cookie.rotation + 360
            duration: 18000
            loops: Animation.Infinite
        }

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        Connections {
            target: root
            function onAmpChanged() { cookie.requestPaint(); }
            function onFillColorChanged() { cookie.requestPaint(); }
            function onPlayingChanged() { cookie.requestPaint(); }
        }
        Connections {
            target: btnArea
            function onContainsMouseChanged() { cookie.requestPaint(); }
            function onPressedChanged() { cookie.requestPaint(); }
        }

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const cx = width / 2;
            const cy = height / 2;
            const maxR = Math.min(cx, cy) - 1;
            const amp = root.amp;
            const baseR = maxR / (1 + Math.max(amp, 0.001));
            const lobes = 10;
            const steps = 120;

            ctx.beginPath();
            for (let i = 0; i <= steps; i++) {
                const theta = (i / steps) * Math.PI * 2;
                const r = baseR * (1 + amp * Math.cos(lobes * theta));
                const x = cx + Math.cos(theta) * r;
                const y = cy + Math.sin(theta) * r;
                if (i === 0) ctx.moveTo(x, y);
                else ctx.lineTo(x, y);
            }
            ctx.closePath();

            ctx.fillStyle = btnArea.pressed
                ? Qt.darker(root.fillColor, 1.12)
                : btnArea.containsMouse
                    ? Qt.lighter(root.fillColor, 1.08)
                    : root.fillColor;
            ctx.fill();
        }
    }

    ThemedIcon {
        anchors.centerIn: parent
        name: root.playing ? "pause" : "play"
        size: root.iconSize
        color: root.fgColor
    }

    MouseArea {
        id: btnArea
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}
