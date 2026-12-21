import QtQuick
import QtQuick.Effects
import QtQuick.Window

// Self-contained SVG icon renderer for Abricos Greeter (recolors pure-white pack SVGs).
Item {
    id: root

    property string name: ""
    property color color: GreeterTheme.text
    property real size: Math.round(18 * GreeterTheme.fontScale)

    implicitWidth: size
    implicitHeight: size

    Image {
        id: img
        readonly property real _dpr: Math.max(1, Window.window ? Window.window.devicePixelRatio : 1)
        anchors.fill: parent
        visible: false
        source: root.name !== "" ? GreeterTheme.iconUrl(root.name) : ""
        sourceSize.width: Math.max(1, Math.ceil(root.size * _dpr))
        sourceSize.height: Math.max(1, Math.ceil(root.size * _dpr))
        fillMode: Image.PreserveAspectFit
        smooth: true
    }

    MultiEffect {
        anchors.fill: img
        visible: root.name !== ""
        source: root.name !== "" ? img : null
        autoPaddingEnabled: false
        colorization: 1.0
        colorizationColor: root.color
    }
}
