import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"

// Desktop system resource monitor widget: live CPU, RAM, and NVIDIA GPU cards with temperatures.
// Click-through when locked (interactive: false) with frosted compositor blur via LockedWidgetWindow.
Item {
    id: root

    // Standard desktop widget contract (injected by DraggableWidgetFrame / LockedWidgetWindow).
    property var widgetData: ({})
    property string screenName: ""
    property real widgetScale: 1.0
    property bool editing: false

    property bool _holding: false
    readonly property real baseWidth: Math.round(290 * Theme.fontScale)

    function _syncHold(on) {
        if (on === root._holding)
            return;
        root._holding = on;
        if (on) SystemStatsService.acquire("all");
        else SystemStatsService.release("all");
    }

    implicitWidth: Math.max(1, Math.round(panel.width * root.widgetScale))
    implicitHeight: Math.max(1, Math.round(panel.implicitHeight * root.widgetScale))

    Component.onCompleted: root._syncHold(true)
    Component.onDestruction: root._syncHold(false)

    component MetricCard: MenuCard {
        id: card
        property string icon: ""
        property string label: ""
        property string value: ""
        property string detail: ""
        property real fraction: 0
        property bool hot: false

        pad: Math.round(Theme.menuPadding * 0.78)
        spacing: Math.round(6 * Theme.fontScale)

        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(6 * Theme.fontScale)

            ThemedIcon {
                name: card.icon
                size: Math.round(Theme.menuIconSize * 0.95)
                color: card.hot ? Theme.urgent : Theme.badgeFill
            }
            StyledText {
                text: card.label
                font.weight: Font.Bold
                font.pixelSize: Theme.menuFontSizeSmall
            }
            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                text: card.detail
                dim: true
                elide: Text.ElideRight
                font.pixelSize: Theme.menuFontSizeSmall
            }
            StyledText {
                text: card.value
                font.weight: Font.Bold
                color: card.hot ? Theme.urgent : Theme.text
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.max(4, Math.round(5 * Theme.fontScale))
            radius: height / 2
            color: Theme.surfaceHover

            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, card.fraction))
                height: parent.height
                radius: height / 2
                color: card.hot ? Theme.urgent : Theme.badgeFill

                Behavior on width {
                    enabled: Theme.animEnabled
                    NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing }
                }
            }
        }
    }

    Rectangle {
        id: panel

        width: root.baseWidth
        implicitHeight: col.implicitHeight + Theme.menuPadding * 2
        height: implicitHeight
        radius: Theme.menuRadius
        color: Theme.menuBg
        border.width: Theme.thinBorderWidth
        border.color: Theme.menuBorder
        transformOrigin: Item.TopLeft
        scale: root.widgetScale

        Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durNormal } }


        ColumnLayout {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.menuPadding
            spacing: Theme.menuSpacing

            MetricCard {
                icon: "cpu"
                label: "CPU"
                value: Math.round(SystemStatsService.cpu) + "%"
                detail: {
                    const parts = [];
                    if (SystemStatsService.cpuTemp > 0) parts.push(SystemStatsService.cpuTemp + " °C");
                    if (SystemStatsService.cpuThreads > 0) parts.push(SystemStatsService.cpuThreads + "T");
                    return parts.join(" · ");
                }
                fraction: SystemStatsService.cpu / 100
                hot: SystemStatsService.cpu >= 90 || SystemStatsService.cpuTemp >= 88
            }

            MetricCard {
                icon: "ram"
                label: "RAM"
                value: Math.round(SystemStatsService.ram) + "%"
                detail: SystemStatsService.ramTotalGiB > 0
                    ? SystemStatsService.ramUsedGiB.toFixed(1) + " / " + SystemStatsService.ramTotalGiB.toFixed(1) + " GiB"
                    : "—"
                fraction: SystemStatsService.ram / 100
                hot: SystemStatsService.ram >= 90
            }

            MetricCard {
                visible: SystemStatsService.gpuAvailable
                icon: "gpu"
                label: "GPU"
                value: SystemStatsService.gpuSleeping ? "off" : Math.round(SystemStatsService.gpu) + "%"
                detail: {
                    if (SystemStatsService.gpuSleeping) return "Sleeping";
                    const parts = [];
                    if (SystemStatsService.gpuTemp > 0) parts.push(SystemStatsService.gpuTemp + " °C");
                    if (SystemStatsService.gpuMemTotalMiB > 0)
                        parts.push((SystemStatsService.gpuMemUsedMiB / 1024).toFixed(1) + " / "
                                   + (SystemStatsService.gpuMemTotalMiB / 1024).toFixed(1) + " GiB");
                    return parts.join(" · ");
                }
                fraction: SystemStatsService.gpuSleeping ? 0 : SystemStatsService.gpu / 100
                hot: !SystemStatsService.gpuSleeping && (SystemStatsService.gpu >= 90 || SystemStatsService.gpuTemp >= 85)
            }
        }
    }
}
