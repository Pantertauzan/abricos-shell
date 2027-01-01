import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Compact Monday-first Month Calendar Bento card with today circle highlight and month arrows.
MenuCard {
    id: root

    property bool active: true
    property int viewYear: TimeService.now.getFullYear()
    property int viewMonth: TimeService.now.getMonth()
    property string monthFormat: "MMM yyyy"
    property real cellSize: Math.round(22 * Theme.fontScale)

    readonly property int todayKey: TimeService.now.getFullYear() * 10000
        + (TimeService.now.getMonth() + 1) * 100 + TimeService.now.getDate()
    readonly property bool isCurrentMonth: root.viewYear === TimeService.now.getFullYear()
        && root.viewMonth === TimeService.now.getMonth()
    readonly property string monthLabel: TimeService.formatDate(new Date(viewYear, viewMonth, 1), root.monthFormat)
    readonly property bool _large: root.cellSize >= Math.round(28 * Theme.fontScale)
    readonly property var cells: {
        const first = new Date(root.viewYear, root.viewMonth, 1);
        const offset = (first.getDay() + 6) % 7;
        const out = [];
        for (let i = 0; i < 42; i++) {
            const d = new Date(root.viewYear, root.viewMonth, 1 - offset + i);
            out.push({
                day: d.getDate(),
                inMonth: d.getMonth() === root.viewMonth,
                key: d.getFullYear() * 10000 + (d.getMonth() + 1) * 100 + d.getDate()
            });
        }
        return out;
    }

    function shiftMonth(delta) {
        const d = new Date(root.viewYear, root.viewMonth + delta, 1);
        root.viewYear = d.getFullYear();
        root.viewMonth = d.getMonth();
    }

    function goToday() {
        const d = TimeService.now;
        root.viewYear = d.getFullYear();
        root.viewMonth = d.getMonth();
    }

    pad: Math.round(Theme.menuPadding * 0.7)
    spacing: Math.round(5 * Theme.fontScale)

    RowLayout {
        Layout.fillWidth: true
        spacing: Math.round(4 * Theme.fontScale)

        CircleIconButton {
            icon: "chevron-left"
            size: Math.round((root._large ? 26 : 20) * Theme.fontScale)
            onClicked: root.shiftMonth(-1)
        }
        StyledText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: root.monthLabel
            font.pixelSize: root._large ? Theme.menuFontSize : Theme.menuFontSizeSmall
            font.weight: Font.Bold
            color: Theme.text
        }
        CircleIconButton {
            icon: "chevron-right"
            size: Math.round((root._large ? 26 : 20) * Theme.fontScale)
            onClicked: root.shiftMonth(1)
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 7
        rowSpacing: Math.round((root._large ? 4 : 2) * Theme.fontScale)
        columnSpacing: Math.round(2 * Theme.fontScale)

        Repeater {
            model: TimeService.dayHeaders
            delegate: StyledText {
                required property string modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                font.pixelSize: Math.max(9, Math.round((root._large ? 11 : 10) * Theme.fontScale))
                font.weight: Font.Bold
                color: Theme.accent
            }
        }

        Repeater {
            model: root.cells
            delegate: Item {
                id: cell
                required property var modelData
                readonly property bool isToday: modelData.inMonth && modelData.key === root.todayKey

                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: root.cellSize

                Rectangle {
                    anchors.centerIn: parent
                    width: root.cellSize
                    height: root.cellSize
                    radius: Math.round(height * 0.30)
                    color: cell.isToday ? Theme.badgeFill : "transparent"

                    StyledText {
                        anchors.centerIn: parent
                        text: String(cell.modelData.day)
                        font.pixelSize: Math.max(9, Math.round((root._large ? 12 : 10.5) * Theme.fontScale))
                        font.weight: cell.isToday ? Font.Bold : Font.Normal
                        color: cell.isToday ? Theme.badgeFg
                             : !cell.modelData.inMonth ? Theme.textFaint
                             : Theme.text
                    }
                }
            }
        }
    }
}
