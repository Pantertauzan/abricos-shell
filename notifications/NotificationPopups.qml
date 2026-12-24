import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services"

// Floating themed notification popups on the focused monitor at ConfigService.options.notifPosition.
PanelWindow {
    id: win

    readonly property string position: ConfigService.options.notifPosition
    readonly property bool atBottom: win.position.startsWith("bottom")
    readonly property bool atRight: win.position.endsWith("right")
    readonly property var targetScreen: {
        const screens = Array.from(Quickshell.screens);
        return screens.find(s => s.name === WindowService.focusedMonitor) ?? screens[0] ?? null;
    }
    readonly property var cards: win.atBottom ? NotificationService.popups.slice().reverse()
                                              : NotificationService.popups
    readonly property int maxHeight: targetScreen
        ? Math.max(120, targetScreen.height - Theme.barOuterHeight - Theme.menuGap * 2)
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
    margins.top: win.atBottom ? 0 : (Theme.barAtBottom ? Theme.menuGap : Theme.barOuterHeight + Theme.menuGap)
    margins.bottom: win.atBottom ? (Theme.barAtBottom ? Theme.barOuterHeight + Theme.menuGap : Theme.menuGap) : 0
    margins.left: win.atRight ? 0 : Theme.menuGap
    margins.right: win.atRight ? Theme.menuGap : 0
    implicitWidth: Theme.notifWidth
    implicitHeight: Math.min(win.maxHeight, Math.max(1, stack.implicitHeight))
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region { item: stack }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-notifications"

    ListModel { id: cardModel }

    ColumnLayout {
        id: stack
        width: win.width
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
