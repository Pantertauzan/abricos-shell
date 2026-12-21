import QtQuick
import QtQuick.Layouts
import "../services"

// Desktop clock widget: login-screen style time & date display (matches greeter/GreeterScreen.qml).
// Driven by shared TimeService.now (zero extra timers) and lightweight offset text shadows
// (zero GPU FBO/shader memory) for legibility on both dark and bright wallpapers.
ColumnLayout {
    id: root

    // Standard desktop widget contract (injected by DraggableWidgetFrame / LockedWidgetWindow).
    property var widgetData: ({})
    property string screenName: ""
    property real widgetScale: 1.0
    property bool editing: false

    readonly property real s: Math.max(0.5, Theme.fontScale * root.widgetScale)
    readonly property int timePx: Math.round(78 * s)
    readonly property int datePx: Math.round(18 * s)
    readonly property color shadowColor: Qt.alpha(Theme.contrastOn(Theme.text), 0.38)
    readonly property bool use12h: /h|ap|AP/.test(String(ConfigService.options.clockFormat ?? "").replace(/'[^']*'/g, ""))
    readonly property string timeText: TimeService.format(root.use12h ? "h:mm AP" : "HH:mm")
    readonly property string dateText: TimeService.format("dddd, d MMMM yyyy")

    spacing: Math.round(4 * s)

    // Large bold time readout matching greeter/GreeterScreen.qml
    Item {
        Layout.alignment: Qt.AlignHCenter
        implicitWidth: mainTime.implicitWidth
        implicitHeight: mainTime.implicitHeight

        Text {
            x: 0
            y: Math.max(1, Math.round(2 * root.s))
            text: root.timeText
            color: root.shadowColor
            font.family: Theme.fontFamily
            font.pixelSize: root.timePx
            font.weight: Font.Bold
            lineHeight: 0.96
        }

        Text {
            id: mainTime
            text: root.timeText
            color: Theme.text
            font.family: Theme.fontFamily
            font.pixelSize: root.timePx
            font.weight: Font.Bold
            lineHeight: 0.96
        }
    }

    // Medium full date underneath
    Item {
        Layout.alignment: Qt.AlignHCenter
        implicitWidth: mainDate.implicitWidth
        implicitHeight: mainDate.implicitHeight

        Text {
            x: 0
            y: Math.max(1, Math.round(1.5 * root.s))
            text: root.dateText
            color: root.shadowColor
            font.family: Theme.fontFamily
            font.pixelSize: root.datePx
            font.weight: Font.Medium
        }

        Text {
            id: mainDate
            text: root.dateText
            color: Theme.textDim
            font.family: Theme.fontFamily
            font.pixelSize: root.datePx
            font.weight: Font.Medium
        }
    }
}
