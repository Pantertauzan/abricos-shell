import QtQuick
import "../services"

// Row of 3 open-ring dual-arc circular gauges (GPU left, larger CPU center, Memory/Storage right).
// Each ring leaves a clean bottom-right gap (355°..50°) for its secondary readout.
Item {
    id: root

    property bool active: true
    property real uiScale: 1.0
    property bool compact: false

    readonly property real sf: Math.max(0.5, Theme.fontScale * root.uiScale)
    readonly property int gaugeCount: SystemStatsService.gpuAvailable ? 3 : 2
    readonly property real gap: Math.round((root.compact ? 10 : 8) * sf)
    readonly property real _baseSide: Math.round((root.compact ? 124 : 108) * sf)
    readonly property real _widthFactor: SystemStatsService.gpuAvailable ? (3.22 * 1.08) : (2.22 * 1.08)
    readonly property real _fitW: root.width > 0
        ? Math.floor((root.width - root.gap * (root.gaugeCount - 1)) / root._widthFactor)
        : root._baseSide
    readonly property real _fitH: root.compact && root.height > 0
        ? Math.floor(root.height / 1.22)
        : root._baseSide
    readonly property int sideRingSize: Math.max(root.compact ? 42 : 56, Math.min(root._baseSide, root._fitW, root._fitH))
    readonly property int centerRingSize: Math.round(root.sideRingSize * 1.22)

    function fmtGiB(v) {
        return v >= 100 ? Math.round(v) + "GiB" : v.toFixed(1) + "GiB";
    }

    implicitWidth: Math.round(root._baseSide * root._widthFactor + root.gap * (root.gaugeCount - 1))
    implicitHeight: root.centerRingSize

    component GaugeRing: Item {
        id: g

        property int ringSize: 108
        property string primaryText: ""
        property string primaryLabel: ""
        property string secondaryText: ""
        property string secondaryLabel: ""
        property real topFraction: 0
        property real bottomFraction: 0
        property bool topHot: false
        property bool bottomHot: false
        property bool secondaryIsBottom: false

        readonly property int rightExt: Math.round(g.ringSize * 0.08)

        width: g.ringSize + g.rightExt
        height: g.ringSize

        Canvas {
            id: canvas
            width: g.ringSize
            height: g.ringSize
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            antialiasing: true
            renderStrategy: Canvas.Cooperative

            property real animTop: Math.max(0, Math.min(1, g.topFraction))
            property real animBottom: Math.max(0, Math.min(1, g.bottomFraction))

            Behavior on animTop {
                enabled: root.active && Theme.animEnabled
                NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing }
            }
            Behavior on animBottom {
                enabled: root.active && Theme.animEnabled
                NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing }
            }

            onAnimTopChanged: requestPaint()
            onAnimBottomChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()

            Connections {
                target: g
                function onTopHotChanged() { canvas.requestPaint(); }
                function onBottomHotChanged() { canvas.requestPaint(); }
            }
            Connections {
                target: Theme
                function onBadgeFillChanged() { canvas.requestPaint(); }
                function onAccentChanged() { canvas.requestPaint(); }
                function onUrgentChanged() { canvas.requestPaint(); }
            }

            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const cx = width / 2;
                const cy = height / 2;
                const sw = Math.max(4, Math.round(g.ringSize * 0.068));
                const r = Math.max(1, Math.min(cx, cy) - sw / 2 - 1);
                const deg = Math.PI / 180;

                ctx.lineWidth = sw;
                ctx.lineCap = "round";

                ctx.beginPath();
                ctx.arc(cx, cy, r, 50 * deg, 355 * deg, false);
                ctx.strokeStyle = Qt.alpha(Theme.badgeFill, 0.24);
                ctx.stroke();

                if (animBottom > 0.005) {
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, 50 * deg, (50 + animBottom * 130) * deg, false);
                    ctx.strokeStyle = g.bottomHot ? Theme.urgent : Theme.badgeFill;
                    ctx.stroke();
                }

                if (animTop > 0.005) {
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, 225 * deg, (225 + animTop * 130) * deg, false);
                    ctx.strokeStyle = g.topHot ? Theme.urgent : Theme.accent;
                    ctx.stroke();
                }
            }
        }

        Column {
            anchors.centerIn: canvas
            anchors.horizontalCenterOffset: -Math.round(g.ringSize * 0.025)
            anchors.verticalCenterOffset: -Math.round(g.ringSize * 0.03)
            spacing: Math.max(0, Math.round(g.ringSize * 0.01))

            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: g.primaryText
                font.pixelSize: Math.max(10, Math.round(g.ringSize * 0.175))
                font.weight: Font.DemiBold
                color: (g.secondaryIsBottom ? g.topHot : g.bottomHot) ? Theme.urgent : Theme.text
            }

            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: g.primaryLabel
                font.pixelSize: Math.max(8, Math.round(g.ringSize * 0.088))
                color: Theme.textDim
            }
        }

        Column {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.round(g.ringSize * 0.18)
            spacing: 0

            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: g.secondaryText
                font.pixelSize: Math.max(8, Math.round(g.ringSize * 0.098))
                font.weight: Font.DemiBold
                color: (g.secondaryIsBottom ? g.bottomHot : g.topHot) ? Theme.urgent : Theme.textDim
            }

            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: g.secondaryLabel
                font.pixelSize: Math.max(7, Math.round(g.ringSize * 0.078))
                color: Theme.textFaint
            }
        }
    }

    Row {
        anchors.centerIn: parent
        spacing: root.gap

        GaugeRing {
            visible: SystemStatsService.gpuAvailable
            anchors.verticalCenter: parent.verticalCenter
            ringSize: root.sideRingSize
            primaryText: SystemStatsService.gpuSleeping
                ? "off"
                : SystemStatsService.gpuTemp > 0 ? SystemStatsService.gpuTemp + "°C" : "—°C"
            primaryLabel: "GPU temp"
            secondaryText: SystemStatsService.gpuSleeping ? "0%" : Math.round(SystemStatsService.gpu) + "%"
            secondaryLabel: "Usage"
            topFraction: !root.active || SystemStatsService.gpuSleeping
                ? 0 : Math.max(0, Math.min(1, SystemStatsService.gpu / 100))
            bottomFraction: !root.active || SystemStatsService.gpuSleeping
                ? 0 : Math.max(0, Math.min(1, SystemStatsService.gpuTemp / 100))
            topHot: !SystemStatsService.gpuSleeping && SystemStatsService.gpu >= 90
            bottomHot: !SystemStatsService.gpuSleeping && SystemStatsService.gpuTemp >= 85
            secondaryIsBottom: false
        }

        GaugeRing {
            anchors.verticalCenter: parent.verticalCenter
            ringSize: root.centerRingSize
            primaryText: SystemStatsService.cpuTemp > 0
                ? SystemStatsService.cpuTemp + "°C"
                : Math.round(SystemStatsService.cpu) + "%"
            primaryLabel: SystemStatsService.cpuTemp > 0 ? "CPU temp" : "CPU"
            secondaryText: Math.round(SystemStatsService.cpu) + "%"
            secondaryLabel: "Usage"
            topFraction: !root.active ? 0 : Math.max(0, Math.min(1, SystemStatsService.cpu / 100))
            bottomFraction: !root.active ? 0
                : (SystemStatsService.cpuTemp > 0
                    ? Math.max(0, Math.min(1, SystemStatsService.cpuTemp / 100))
                    : Math.max(0, Math.min(1, SystemStatsService.cpu / 100)))
            topHot: SystemStatsService.cpu >= 90
            bottomHot: SystemStatsService.cpuTemp >= 88
                || (SystemStatsService.cpuTemp <= 0 && SystemStatsService.cpu >= 90)
            secondaryIsBottom: false
        }

        GaugeRing {
            anchors.verticalCenter: parent.verticalCenter
            ringSize: root.sideRingSize
            primaryText: SystemStatsService.ramTotalGiB > 0
                ? root.fmtGiB(SystemStatsService.ramUsedGiB) : "—"
            primaryLabel: "Memory"
            secondaryText: SystemStatsService.diskTotalGiB > 0
                ? root.fmtGiB(SystemStatsService.diskUsedGiB) : "—"
            secondaryLabel: "Storage"
            topFraction: !root.active ? 0 : Math.max(0, Math.min(1, SystemStatsService.ram / 100))
            bottomFraction: !root.active ? 0 : Math.max(0, Math.min(1, SystemStatsService.disk / 100))
            topHot: SystemStatsService.ram >= 90
            bottomHot: SystemStatsService.disk >= 90
            secondaryIsBottom: true
        }
    }
}
