import QtQuick
import QtQuick.Layouts
import "../services"

// Rounded inner widget card inside floating popup windows (tinted by colorCardBg).
Rectangle {
    id: root

    property real pad: Theme.menuPadding
    property real spacing: Theme.menuSpacing
    property color fill: Theme.cardBg
    property color borderColor: Theme.cardBorder
    property bool showBorder: true
    default property alias content: body.data

    Layout.fillWidth: true
    implicitHeight: body.implicitHeight + root.pad * 2
    radius: Theme.menuRadius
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

    ColumnLayout {
        id: body
        anchors.fill: parent
        anchors.margins: root.pad
        spacing: root.spacing
    }
}
