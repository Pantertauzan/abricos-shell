import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"

// Center top-bar button displaying active window title (or "Desktop" + monitor icon).
// Clicking drops down the centered Start Menu drawer.
Rectangle {
    id: root

    property string screenName: ""
    readonly property string rawTitle: {
        void MangoService.titlesRev;
        void MangoService.available;
        return (MangoService.activeTitleForMonitor(root.screenName) ?? "").trim();
    }
    readonly property string displayTitle: rawTitle !== "" ? rawTitle : "Desktop"
    readonly property string startMenuId: PopupService.makeId("start", root.screenName)
    readonly property bool startOpen: PopupService.isOpen(root.startMenuId)
    readonly property real maxW: Math.max(120, Math.round(ConfigService.options.windowTitleMaxWidth * Theme.fontScale))

    implicitWidth: Math.min(maxW, row.implicitWidth + Math.round(20 * Theme.scale))
    implicitHeight: Theme.badgeHeight
    radius: Theme.barItemRadius
    color: root.startOpen ? Theme.barPillBg : (area.containsMouse ? Qt.alpha(Theme.text, 0.14) : "transparent")

    Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }

    RowLayout {
        id: row
        anchors.centerIn: parent
        width: Math.min(implicitWidth, root.width - Math.round(16 * Theme.scale))
        spacing: Math.round(6 * Theme.scale)

        StyledText {
            Layout.fillWidth: true
            text: root.displayTitle
            color: root.startOpen ? Theme.accent : Theme.text
            font.pixelSize: Theme.fontSize
            font.weight: Font.Medium
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
        }

        ThemedIcon {
            Layout.alignment: Qt.AlignVCenter
            name: "monitor"
            size: Math.round(Theme.iconSize * 0.92)
            color: root.startOpen ? Theme.accent : Theme.text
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
