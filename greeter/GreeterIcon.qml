import QtQuick
import QtQuick.Effects
import QtQuick.Window
import "."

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
        readonly property real _px: Math.max(1, Math.ceil((root.size > 0 ? root.size : 16) * _dpr))
        anchors.fill: parent
        visible: false
        source: root.name !== "" ? GreeterTheme.iconUrl(root.name) : ""
        sourceSize.width: _px
        sourceSize.height: _px
        fillMode: Image.PreserveAspectFit
        smooth: true
    }

    MultiEffect {
        anchors.fill: img
        visible: root.name !== "" && img.status === Image.Ready
        source: root.name !== "" && img.status === Image.Ready ? img : null
        autoPaddingEnabled: false
        colorization: 1.0
        colorizationColor: root.color
    }
}
