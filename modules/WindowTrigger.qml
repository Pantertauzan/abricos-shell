import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"

// Center top-bar button displaying active window title (or "Desktop" + monitor icon).
// Clicking drops down the centered Start Menu drawer.
Rectangle {
    id: root

    property string screenName: ""
    property bool centered: true
    property real maxWidthOverride: 0
    readonly property string rawTitle: {
        void MangoService.titlesRev;
        void MangoService.available;
        return (MangoService.activeTitleForMonitor(root.screenName) ?? "").trim();
    }
    readonly property string displayTitle: rawTitle !== "" ? rawTitle : "Desktop"
    readonly property string startMenuId: PopupService.makeId("start", root.screenName)
    readonly property bool startOpen: PopupService.isOpen(root.startMenuId)
    readonly property real cfgMaxW: Math.max(120, Math.round(ConfigService.options.windowTitleMaxWidth * Theme.fontScale))
    readonly property real maxW: root.maxWidthOverride > 0 ? Math.min(root.cfgMaxW, root.maxWidthOverride) : root.cfgMaxW

    implicitWidth: Math.min(root.maxW, row.implicitWidth + Math.round(16 * Theme.scale))
    implicitHeight: Theme.badgeHeight
    radius: Theme.barItemRadius
    color: root.startOpen ? Theme.barPillBg : (area.containsMouse ? Qt.alpha(Theme.text, 0.14) : "transparent")

    Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }

    RowLayout {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        anchors.horizontalCenter: root.centered ? parent.horizontalCenter : undefined
        anchors.left: root.centered ? undefined : parent.left
        anchors.leftMargin: root.centered ? 0 : Math.round(8 * Theme.scale)
        width: Math.max(0, Math.min(implicitWidth, root.width - Math.round(16 * Theme.scale)))
        spacing: Math.round(6 * Theme.scale)

        ThemedIcon {
            Layout.alignment: Qt.AlignVCenter
            name: "monitor"
            size: Math.round(Theme.iconSize * 0.92)
            color: root.startOpen ? Theme.accent : Theme.text
        }

        StyledText {
            Layout.fillWidth: true
            text: root.displayTitle
            color: root.startOpen ? Theme.accent : Theme.text
            font.pixelSize: Theme.fontSize
            font.weight: Font.Medium
            elide: Text.ElideRight
            horizontalAlignment: root.centered ? Text.AlignHCenter : Text.AlignLeft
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
