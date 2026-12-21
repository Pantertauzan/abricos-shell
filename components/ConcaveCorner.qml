import QtQuick
import "../services"

// Inverse quarter-circle concave fillet used to seamlessly fuse attached drawers & the bottom dock
// into the top bar / bottom screen edge without overlapping translucent backgrounds.
Canvas {
    id: root

    property real radius: Theme.earRadius
    property color fillColor: Theme.drawerBg
    // "top-left" (right ear of top drawer), "top-right" (left ear of top drawer),
    // "bottom-left" (right ear of bottom dock), "bottom-right" (left ear of bottom dock).
    property string corner: "top-left"

    implicitWidth: Math.max(0, Math.round(radius))
    implicitHeight: Math.max(0, Math.round(radius))
    width: implicitWidth
    height: implicitHeight
    visible: radius > 0
    antialiasing: true
    renderStrategy: Canvas.Cooperative

    onFillColorChanged: requestPaint()
    onRadiusChanged: requestPaint()
    onCornerChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        const r = Math.min(width, height);
        ctx.reset();
        if (r <= 0) return;

        ctx.beginPath();
        if (root.corner === "top-left") {
            ctx.moveTo(0, 0);
            ctx.lineTo(r, 0);
            ctx.arc(r, r, r, -Math.PI / 2, Math.PI, true);
            ctx.closePath();
        } else if (root.corner === "top-right") {
            ctx.moveTo(r, 0);
            ctx.lineTo(r, r);
            ctx.arc(0, r, r, 0, -Math.PI / 2, true);
            ctx.closePath();
        } else if (root.corner === "bottom-left") {
            ctx.moveTo(0, r);
            ctx.lineTo(0, 0);
            ctx.arc(r, 0, r, Math.PI, Math.PI / 2, true);
            ctx.closePath();
        } else {
            ctx.moveTo(r, r);
            ctx.lineTo(0, r);
            ctx.arc(0, 0, r, Math.PI / 2, 0, true);
            ctx.closePath();
        }
        ctx.fillStyle = root.fillColor;
        ctx.fill();
    }
}
