import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services"
import "../components"

// Themed notification popups on the focused monitor at ConfigService.options.notifPosition.
// Styled as an attached corner box matching the Quick Settings drawer.
PanelWindow {
    id: win

    readonly property string position: ConfigService.options.notifPosition
    readonly property bool atBottom: win.position.startsWith("bottom")
    readonly property bool atRight: win.position.endsWith("right")
    readonly property int earSize: (!win.atBottom && Theme.earRadius > 0) ? Theme.earRadius : 0
    readonly property int bodyPad: Math.round(Theme.menuPadding * 0.9)
    readonly property var targetScreen: {
        const screens = Array.from(Quickshell.screens);
        return screens.find(s => s.name === MangoService.focusedMonitor) ?? screens[0] ?? null;
    }
    readonly property var cards: win.atBottom ? NotificationService.popups.slice().reverse()
                                              : NotificationService.popups
    readonly property int maxHeight: targetScreen
        ? Math.max(120, targetScreen.height - Theme.barOuterHeight - Theme.edgeMargin)
        : 900
    readonly property var _byId: ({})
    property int _rev: 0

    function _syncModel() {
        const list = win.cards ?? [];
        const wanted = [];
        const keep = Object.create(null);
        for (let i = 0; i < list.length; i++) {
            const n = list[i];
            if (!n) continue;
            const key = String(n.id);
            win._byId[key] = n;
            keep[key] = true;
            wanted.push(key);
        }
        for (let i = cardModel.count - 1; i >= 0; i--) {
            if (!keep[cardModel.get(i).nid])
                cardModel.remove(i);
        }
        for (let i = 0; i < wanted.length; i++) {
            const key = wanted[i];
            let found = -1;
            for (let j = i; j < cardModel.count; j++) {
                if (cardModel.get(j).nid === key) { found = j; break; }
            }
            if (found < 0) cardModel.insert(i, { nid: key });
            else if (found !== i) cardModel.move(found, i, 1);
        }
        for (const k of Object.keys(win._byId)) {
            if (!keep[k]) delete win._byId[k];
        }
        win._rev++;
    }

    Component.onCompleted: _syncModel()
    onCardsChanged: _syncModel()

    screen: win.targetScreen
    visible: NotificationService.enabled && NotificationService.popups.length > 0
    anchors.top: !win.atBottom
    anchors.bottom: win.atBottom
    anchors.left: !win.atRight
    anchors.right: win.atRight
    margins.top: win.atBottom ? 0 : Theme.barOuterHeight
    margins.bottom: 0
    margins.left: 0
    margins.right: 0
    implicitWidth: Theme.notifWidth + win.earSize
    implicitHeight: Math.min(win.maxHeight, Math.max(1, stack.implicitHeight + win.bodyPad * 2 + 2))
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region { item: drawerBox }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-notifications"

    ListModel { id: cardModel }

    // Concave ear joining flush into the top bar, matching Quick Settings (AttachedDrawer).
    ConcaveCorner {
        visible: !win.atBottom && win.earSize > 0
        corner: win.atRight ? "top-right" : "top-left"
        radius: Theme.earRadius
        fillColor: drawerBox.color
        x: win.atRight ? 0 : drawerBox.width
        y: 0
    }

    Rectangle {
        id: drawerBox
        x: win.atRight ? win.earSize : 0
        y: 0
        width: Theme.notifWidth
        height: parent.height
        color: Theme.drawerBg
        topLeftRadius: win.atBottom && win.atRight ? Theme.drawerRadius : 0
        topRightRadius: win.atBottom && !win.atRight ? Theme.drawerRadius : 0
        bottomLeftRadius: !win.atBottom && win.atRight ? Theme.drawerRadius : 0
        bottomRightRadius: !win.atBottom && !win.atRight ? Theme.drawerRadius : 0
        clip: true

        Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durNormal } }

        Rectangle {
            visible: !win.atBottom
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: win.bodyPad
            anchors.rightMargin: win.bodyPad
            height: 1
            color: Theme.border
            opacity: 0.75
        }

        ColumnLayout {
            id: stack
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: win.bodyPad + (win.atBottom ? 0 : 1)
            anchors.leftMargin: win.bodyPad
            anchors.rightMargin: win.bodyPad
            spacing: Theme.menuSpacing

            Repeater {
                model: cardModel

                delegate: NotificationCard {
                    required property string nid
                    Layout.fillWidth: true
                    notification: { void win._rev; return win._byId[nid] ?? null; }
                }
            }
        }
    }
}
