import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"

// Left top-bar button displaying active window title (or "Desktop") with a leading monitor icon.
// Clicking drops down the centered Start Menu drawer.
Rectangle {
    id: root

    property string screenName: ""
    property real maxWidthOverride: 0
    readonly property string rawTitle: {
        void MangoService.titlesRev;
        void MangoService.available;
        return (MangoService.activeTitleForMonitor(root.screenName) ?? "").trim();
    }
    readonly property string displayTitle: rawTitle !== "" ? rawTitle : "Desktop"
    readonly property string startMenuId: PopupService.makeId("start", root.screenName)
    readonly property bool startOpen: PopupService.isOpen(root.startMenuId)
    readonly property bool hovered: area.containsMouse
    readonly property real cfgMaxW: Math.max(60, Math.round(ConfigService.options.windowTitleMaxWidth * Theme.fontScale))
    readonly property real maxW: root.maxWidthOverride > 0 ? Math.min(root.cfgMaxW, root.maxWidthOverride) : root.cfgMaxW
    readonly property real padX: Theme.floatingBar ? Math.round(12 * Theme.scale) : Math.round(8 * Theme.scale)

    implicitWidth: Math.min(root.maxW, row.implicitWidth + root.padX * 2)
    implicitHeight: Theme.floatingBar ? Theme.barHeight : Theme.badgeHeight
    radius: Theme.barItemRadius
    color: Theme.floatingBar ? "transparent"
         : (root.startOpen ? Qt.alpha(Theme.text, 0.16) : (area.containsMouse ? Qt.alpha(Theme.text, 0.12) : "transparent"))
    clip: true

    Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }

    RowLayout {
        id: row
        anchors.fill: parent
        anchors.leftMargin: root.padX
        anchors.rightMargin: root.padX
        spacing: Math.round(6 * Theme.scale)

        ThemedIcon {
            Layout.alignment: Qt.AlignVCenter
            name: "monitor"
            size: Math.round(Theme.iconSize * 0.92)
            color: root.startOpen ? Theme.accent : Theme.text
        }

        StyledText {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            text: root.displayTitle
            color: root.startOpen ? Theme.accent : Theme.text
            font.pixelSize: Theme.fontSize
            font.weight: Font.Medium
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignLeft
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: PopupService.toggle(root.startMenuId)
    }
}
