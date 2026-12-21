import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services"

// Themed notification popups on the focused monitor at ConfigService.options.notifPosition.
PanelWindow {
    id: win

    readonly property string position: ConfigService.options.notifPosition
    readonly property bool atBottom: win.position.startsWith("bottom")
    readonly property var targetScreen: {
        const screens = Array.from(Quickshell.screens);
        return screens.find(s => s.name === MangoService.focusedMonitor) ?? screens[0] ?? null;
    }
    readonly property var cards: win.atBottom ? NotificationService.popups.slice().reverse()
                                              : NotificationService.popups
    readonly property int maxHeight: targetScreen
        ? Math.max(120, targetScreen.height - Theme.barOuterHeight - Theme.edgeMargin - Theme.menuGap * 2)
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
    anchors.left: win.position.endsWith("left")
    anchors.right: win.position.endsWith("right")
    margins.top: Theme.barOuterHeight + Theme.menuGap
    margins.bottom: Theme.edgeMargin + Theme.menuGap
    margins.left: Theme.edgeMargin + Theme.menuGap
    margins.right: Theme.edgeMargin + Theme.menuGap
    implicitWidth: Theme.notifWidth
    implicitHeight: Math.min(win.maxHeight, Math.max(1, stack.implicitHeight))
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region { item: stack }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-notifications"
    BackgroundEffect.blurRegion: Theme.menuFrosted && win.visible ? blurRegion : null

    Region { id: blurRegion; item: stack }
    ListModel { id: cardModel }

    ColumnLayout {
        id: stack
        width: parent.width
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
