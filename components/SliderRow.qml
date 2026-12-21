import QtQuick
import QtQuick.Layouts
import "../services"

// Label + value readout above a ThemedSlider. Controlled: bind `value`, handle `moved`.
ColumnLayout {
    id: root

    property string label: ""
    property real from: 0
    property real to: 1
    property real value: 0
    property real stepSize: 0
    property int decimals: 0
    property string suffix: ""
    // Optional custom readout, e.g. v => Math.round(v * 100) + "%"
    property var formatter: null
    property bool wheelEnabled: false

    signal moved(real value)
    signal released(real value)

    spacing: 4
    Layout.fillWidth: true

    RowLayout {
        Layout.fillWidth: true

        StyledText {
            text: root.label
            Layout.fillWidth: true
        }
        StyledText {
            dim: true
            font.pixelSize: Theme.menuFontSizeSmall
            text: root.formatter ? root.formatter(slider.shownValue)
                                 : slider.shownValue.toFixed(root.decimals) + root.suffix
        }
    }

    ThemedSlider {
        id: slider
        from: root.from
        to: root.to
        value: root.value
        stepSize: root.stepSize
        wheelEnabled: root.wheelEnabled
        onMoved: v => root.moved(v)
        onReleased: v => root.released(v)
    }
}
