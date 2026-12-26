import QtQuick
import "../../services"
import "../../components"

// Single system tray icon tile inside TrayStrip pill.
Item {
    id: root

    property var item: null
    property bool menuOpen: false
    signal menuRequested(var trayItem, Item anchor)

    readonly property int iconPx: Math.max(14, Math.round(Theme.badgeHeight * 0.72))

    implicitWidth: iconPx + 6
    implicitHeight: Theme.badgeHeight

    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 2
        anchors.bottomMargin: 2
        radius: Math.max(0, Math.min(Theme.barItemRadius > 0 ? Math.max(1, Theme.barItemRadius - 1) : 0, Math.floor(Math.max(4, height - 4) * 0.32)))
        color: root.menuOpen ? Qt.alpha(Theme.text, 0.22) : (area.containsMouse ? Qt.alpha(Theme.text, 0.14) : "transparent")
        Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
    }

    Image {
        id: iconImg
        anchors.centerIn: parent
        width: root.iconPx
        height: root.iconPx
        source: root.item?.icon ?? ""
        sourceSize: Qt.size(root.iconPx * 2, root.iconPx * 2)
        fillMode: Image.PreserveAspectFit
        smooth: true
        asynchronous: true
        visible: status === Image.Ready
    }

    ThemedIcon {
        anchors.centerIn: parent
        visible: iconImg.status !== Image.Ready
        name: "apps"
        size: root.iconPx - 2
        color: TrayService.needsAttention(root.item) ? Theme.urgent : Theme.textDim
    }

    Rectangle {
        visible: TrayService.needsAttention(root.item)
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 2
        width: 5
        height: 5
        radius: 2.5
        color: Theme.urgent
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            const t = root.item;
            if (!t) return;
            if (mouse.button === Qt.LeftButton || mouse.button === Qt.RightButton) {
                if (t.hasMenu && t.menu)
                    root.menuRequested(t, root);
                else if (typeof t.activate === "function")
                    t.activate();
            } else if (mouse.button === Qt.MiddleButton && typeof t.secondaryActivate === "function") {
                t.secondaryActivate();
            }
        }
        onWheel: wheel => {
            if (root.item && typeof root.item.scroll === "function")
                root.item.scroll(wheel.angleDelta.y, false);
        }
    }
}
