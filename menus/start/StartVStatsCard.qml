import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// 3 vertical pill progress meters (CPU, RAM, GPU) matching mockup 4.
MenuCard {
    id: root

    property bool active: true

    component VMeter: ColumnLayout {
        id: meter
        property string icon: ""
        property real fraction: 0
        property string tip: ""
        property bool unavailable: false

        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: Math.round(6 * Theme.fontScale)

        Item {
            Layout.fillHeight: true
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Math.round(14 * Theme.fontScale)

            Rectangle {
                id: track
                anchors.fill: parent
                radius: Math.round(width / 2)
                color: Theme.surfaceHover
                clip: true

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: meter.unavailable ? 0 : Math.max(Math.round(6 * Theme.fontScale), parent.height * Math.max(0.03, Math.min(1, meter.fraction)))
                    radius: Math.round(width / 2)
                    color: meter.fraction >= 0.9 ? Theme.urgent : Theme.badgeFill

                    Behavior on height {
                        enabled: Theme.animEnabled
                        NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing }
                    }
                }
            }

            MouseArea { id: area; anchors.fill: parent; hoverEnabled: true }
        }

        ThemedIcon {
            Layout.alignment: Qt.AlignHCenter
            name: meter.icon
            size: Math.round(15 * Theme.fontScale)
            color: meter.unavailable ? Theme.textFaint : Theme.accent
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: meter.tip
            font.pixelSize: Math.max(9, Math.round(9.5 * Theme.fontScale))
            color: area.containsMouse ? Theme.text : Theme.textDim
        }
    }

    pad: Math.round(Theme.menuPadding * 0.7)
    spacing: 0

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: Math.round(8 * Theme.fontScale)

        VMeter {
            icon: "cpu"
            fraction: root.active ? SystemStatsService.cpu / 100 : 0
            tip: root.active ? Math.round(SystemStatsService.cpu) + "%" : "—"
        }

        VMeter {
            icon: "ram"
            fraction: root.active ? SystemStatsService.ram / 100 : 0
            tip: root.active ? Math.round(SystemStatsService.ram) + "%" : "—"
        }

        VMeter {
            icon: "gpu"
            unavailable: !SystemStatsService.gpuAvailable || SystemStatsService.gpuSleeping
            fraction: root.active && SystemStatsService.gpuAvailable && !SystemStatsService.gpuSleeping
                ? SystemStatsService.gpu / 100 : 0
            tip: !root.active ? "—"
               : !SystemStatsService.gpuAvailable ? "N/A"
               : SystemStatsService.gpuSleeping ? "off"
               : Math.round(SystemStatsService.gpu) + "%"
        }
    }
}
