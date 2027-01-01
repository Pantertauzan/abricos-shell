import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services"
import "../components"

// Attached themed notification drawer on the focused monitor at ConfigService.options.notifPosition.
// Matches Quick Settings / Bar Settings: solid drawer surface fused flush into the bar or screen edge
// with a concave fillet ear, rounded inner corner, and slide-only roll animation (no fade).
PanelWindow {
    id: win

    readonly property string position: ConfigService.options.notifPosition
    readonly property bool atBottom: win.position.startsWith("bottom")
    readonly property bool atRight: win.position.endsWith("right")
    readonly property bool attachedToBar: win.atBottom === Theme.barAtBottom
    readonly property bool floating: Theme.floatingDrawers
    readonly property real floatGap: win.floating ? Theme.floatingGap : 0
    readonly property real earR: win.floating ? 0 : Theme.earRadius
    readonly property real bodyPad: Math.round(Theme.menuPadding * 0.85)
    readonly property real drawerWidth: Theme.notifWidth
    readonly property var targetScreen: {
        const screens = Array.from(Quickshell.screens);
        return screens.find(s => s.name === MangoService.focusedMonitor) ?? screens[0] ?? null;
    }
    readonly property var cards: win.atBottom ? NotificationService.popups.slice().reverse()
                                              : NotificationService.popups
    readonly property int maxHeight: targetScreen
        ? Math.max(120, targetScreen.height - Theme.barOuterHeight - Math.round(16 * Theme.scale) - win.floatGap * 2)
        : 900
    readonly property var _byId: ({})
    property int _rev: 0
    property bool _closingDrawer: false
    property bool _hasOpened: false
    property bool _heightAnimReady: false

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

    function _rollOpen() {
        win._hasOpened = true;
        win._closingDrawer = false;
        closeAnim.stop();
        if (Theme.animEnabled && Theme.durDrawerOpen > 0) {
            if (drawerWrap.openProgress < 1)
                openAnim.restart();
        } else {
            openAnim.stop();
            drawerWrap.openProgress = 1;
        }
    }

    function _rollClose() {
        openAnim.stop();
        win._closingDrawer = true;
        if (Theme.animEnabled && Theme.durDrawerClose > 0) {
            closeAnim.restart();
        } else {
            closeAnim.stop();
            drawerWrap.openProgress = 0;
        }
    }

    Component.onCompleted: {
        _syncModel();
        _rollOpen();
        Qt.callLater(() => { if (win) win._heightAnimReady = true; });
    }
    onCardsChanged: {
        _syncModel();
        if (cardModel.count > 0 && (!win._hasOpened || win._closingDrawer))
            _rollOpen();
    }

    screen: win.targetScreen
    visible: NotificationService.enabled && NotificationService.popups.length > 0
    anchors.top: !win.atBottom
    anchors.bottom: win.atBottom
    anchors.left: !win.atRight
    anchors.right: win.atRight
    margins.top: win.atBottom ? 0 : (Theme.barAtBottom ? win.floatGap : (Theme.barOuterHeight + Theme.drawerBarGap))
    margins.bottom: win.atBottom ? (Theme.barAtBottom ? (Theme.barOuterHeight + Theme.drawerBarGap) : win.floatGap) : 0
    margins.left: win.atRight ? 0 : win.floatGap
    margins.right: win.atRight ? win.floatGap : 0
    implicitWidth: Math.round(win.drawerWidth + win.earR)
    // Keep the Wayland surface height fixed so adding/removing messages never reallocates the buffer or flickers ConcaveCorner.
    implicitHeight: Math.max(1, Math.round(win.maxHeight))
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region { item: bg }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "abricos-notifications"

    ListModel { id: cardModel }

    NumberAnimation {
        id: openAnim
        target: drawerWrap
        property: "openProgress"
        to: 1
        duration: Theme.durDrawerOpen
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: closeAnim
        target: drawerWrap
        property: "openProgress"
        to: 0
        duration: Theme.durDrawerClose
        easing.type: Easing.InCubic
    }

    Item {
        id: stage
        anchors.fill: parent
        clip: true

        Item {
            id: drawerWrap
            property real openProgress: 0
            property real targetHeight: Math.min(
                win.maxHeight,
                Math.max(1, stack.implicitHeight + win.bodyPad * 2 + (!win.floating && win.attachedToBar ? 1 : 0))
            )

            width: win.drawerWidth
            height: targetHeight
            x: win.atRight ? (stage.width - width) : 0
            y: win.atBottom ? (stage.height - height * openProgress) : (-height * (1 - openProgress))
            opacity: 1

            Behavior on height {
                enabled: Theme.animEnabled && win._heightAnimReady && drawerWrap.openProgress >= 0.99
                NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing }
            }

            // Concave fillet ear fusing the notification drawer seamlessly into the bar or screen edge (connected mode only).
            ConcaveCorner {
                visible: !win.floating && win.earR > 0
                corner: win.atRight
                    ? (win.atBottom ? "bottom-right" : "top-right")
                    : (win.atBottom ? "bottom-left" : "top-left")
                radius: win.earR
                fillColor: bg.color
                x: win.atRight ? -width : bg.width
                y: win.atBottom ? (bg.height - height) : 0
            }

            Rectangle {
                id: bg
                anchors.fill: parent
                color: Theme.drawerBg
                topLeftRadius: win.floating ? Theme.drawerRadius : ((win.atBottom && win.atRight) ? Theme.drawerRadius : 0)
                topRightRadius: win.floating ? Theme.drawerRadius : ((win.atBottom && !win.atRight) ? Theme.drawerRadius : 0)
                bottomLeftRadius: win.floating ? Theme.drawerRadius : ((!win.atBottom && win.atRight) ? Theme.drawerRadius : 0)
                bottomRightRadius: win.floating ? Theme.drawerRadius : ((!win.atBottom && !win.atRight) ? Theme.drawerRadius : 0)
                border.width: win.floating ? Math.max(1, Theme.thinBorderWidth) : 0
                border.color: Theme.menuBorder
                clip: true

                Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durNormal } }

                Rectangle {
                    visible: !win.floating && win.attachedToBar
                    anchors.top: win.atBottom ? undefined : parent.top
                    anchors.bottom: win.atBottom ? parent.bottom : undefined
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
                    anchors.top: win.atBottom ? undefined : parent.top
                    anchors.bottom: win.atBottom ? parent.bottom : undefined
                    anchors.leftMargin: win.bodyPad
                    anchors.rightMargin: win.bodyPad
                    anchors.topMargin: win.atBottom ? 0 : (win.bodyPad + (!win.floating && win.attachedToBar ? 1 : 0))
                    anchors.bottomMargin: win.atBottom ? (win.bodyPad + (!win.floating && win.attachedToBar ? 1 : 0)) : 0
                    spacing: Theme.joinedGap

                    Repeater {
                        model: cardModel

                        delegate: NotificationCard {
                            required property string nid
                            required property int index
                            Layout.fillWidth: true
                            notification: { void win._rev; return win._byId[nid] ?? null; }
                            groupPos: cardModel.count <= 1 ? ""
                                    : index === 0 ? "top"
                                    : index === cardModel.count - 1 ? "bottom"
                                    : "middle"
                            soleCard: cardModel.count <= 1
                            onClosingStarted: {
                                if (cardModel.count <= 1)
                                    win._rollClose();
                            }
                        }
                    }
                }
            }
        }
    }
}
