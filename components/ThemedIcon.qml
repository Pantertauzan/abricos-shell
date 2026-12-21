import QtQuick
import QtQuick.Effects
import QtQuick.Window
import "../services"

// SVG icon from the active icon pack, recolored via MultiEffect without offscreen FBO layers.
// Pack SVGs are pure white (#FFFFFF), so colorization 1.0 yields exactly `color`.
Item {
    id: root

    property string name: ""            // file name without .svg, e.g. "wifi"
    property string pack: ""            // "" = active pack (Theme.iconPack)
    property color color: Theme.badgeFg
    property real size: Theme.iconSize
    property bool asyncLoad: false
    property bool cachePixmap: true

    implicitWidth: size
    implicitHeight: size

    Image {
        id: img
        readonly property real _dpr: Math.max(1, Window.window ? Window.window.devicePixelRatio : 1)
        readonly property real _px: Math.max(1, Math.ceil((root.size > 0 ? root.size : 16) * _dpr))
        anchors.fill: parent
        visible: false
        source: root.name === "" ? ""
              : Theme.iconUrlFor(root.pack !== "" ? root.pack : Theme.iconPack, root.name)
        sourceSize.width: _px
        sourceSize.height: _px
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: false
        asynchronous: root.asyncLoad
        cache: root.cachePixmap
    }

    // Image is already a texture provider: sampling it directly avoids per-icon FBO allocation.
    MultiEffect {
        anchors.fill: img
        visible: root.name !== "" && img.status === Image.Ready
        source: root.name !== "" && img.status === Image.Ready ? img : null
        autoPaddingEnabled: false
        colorization: 1.0
        colorizationColor: root.color
    }
}
