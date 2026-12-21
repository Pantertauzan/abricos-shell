import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Vertical stacked Clock Bento card (HH / ••• / mm / ddd, d) inspired by mockup 4.
MenuCard {
    id: root

    readonly property date nowDate: TimeService.now
    readonly property string hh: Qt.formatTime(nowDate, "HH")
    readonly property string mm: Qt.formatTime(nowDate, "mm")
    readonly property string shortDay: TimeService.formatDate(nowDate, "ddd, d")

    pad: Math.round(Theme.menuPadding * 0.75)
    spacing: 0

    ColumnLayout {
        anchors.centerIn: parent
        spacing: Math.round(4 * Theme.fontScale)

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: root.hh
            font.pixelSize: Math.round(30 * Theme.fontScale)
            font.weight: Font.Bold
            color: Theme.text
        }

        Row {
            Layout.alignment: Qt.AlignHCenter
            spacing: Math.round(5 * Theme.fontScale)

            Repeater {
                model: 3
                delegate: Rectangle {
                    width: Math.max(4, Math.round(5 * Theme.fontScale))
                    height: width
                    radius: width / 2
                    color: Theme.accent
                }
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: root.mm
            font.pixelSize: Math.round(30 * Theme.fontScale)
            font.weight: Font.Bold
            color: Theme.text
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Math.round(6 * Theme.fontScale)
            text: root.shortDay
            font.pixelSize: Theme.menuFontSizeSmall
            color: Theme.textDim
        }
    }
}
