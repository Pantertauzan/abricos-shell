import QtQuick
import QtQuick.Layouts
import "../services"

// Rounded inner widget card inside floating popup windows (tinted by colorCardBg).
Rectangle {
    id: root

    property real pad: Theme.menuPadding
    property real spacing: Theme.menuSpacing
    property real cardRadius: Theme.menuRadius
    // Stacked box grouping: "" (standalone/all rounded), "top", "middle", or "bottom".
    // Where boxes meet, adjacent corners become square (0px) while outer corners stay rounded.
    property string groupPos: ""
    property bool roundTopLeft: true
    property bool roundTopRight: true
    property bool roundBottomLeft: true
    property bool roundBottomRight: true
    property color fill: Theme.cardBg
    property color borderColor: Theme.cardBorder
    property bool showBorder: false
    property alias backdrop: bgHost.data
    default property alias content: body.data

    readonly property bool _sq: Theme.squareJoinedCorners
    readonly property bool _tl: (root._sq && (root.groupPos === "middle" || root.groupPos === "bottom")) ? false : root.roundTopLeft
    readonly property bool _tr: (root._sq && (root.groupPos === "middle" || root.groupPos === "bottom")) ? false : root.roundTopRight
    readonly property bool _bl: (root._sq && (root.groupPos === "top" || root.groupPos === "middle")) ? false : root.roundBottomLeft
    readonly property bool _br: (root._sq && (root.groupPos === "top" || root.groupPos === "middle")) ? false : root.roundBottomRight

    Layout.fillWidth: true
    implicitHeight: body.implicitHeight + root.pad * 2
    topLeftRadius: root._tl ? root.cardRadius : 0
    topRightRadius: root._tr ? root.cardRadius : 0
    bottomLeftRadius: root._bl ? root.cardRadius : 0
    bottomRightRadius: root._br ? root.cardRadius : 0
    color: root.fill
    border.width: root.showBorder ? Math.max(1, Theme.thinBorderWidth) : 0
    border.color: root.borderColor

    Behavior on color {
        enabled: Theme.animEnabled
        ColorAnimation { duration: Theme.durNormal }
    }
    Behavior on border.color {
        enabled: Theme.animEnabled
        ColorAnimation { duration: Theme.durNormal }
    }

    Item {
        id: bgHost
        anchors.fill: parent
        z: 0
    }

    ColumnLayout {
        id: body
        anchors.fill: parent
        anchors.margins: root.pad
        spacing: root.spacing
        z: 1
    }
}
