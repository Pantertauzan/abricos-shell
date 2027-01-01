import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services"

// Full-screen overlay PanelWindow hosting a single curved drawer attached directly beneath the top bar.
// Slides smoothly up-to-down inside a clipped viewport starting at `Theme.barHeight`, so the bar stays
// clickable and translucent concave ears sit beside (never overlapping) the drawer body.
PanelWindow {
    id: popup

    property string menuName: ""
    property string screenName: ""
    property var barWindow: null
    // "left" (Bar Settings), "center" (Start Menu), "right" (Quick Settings), "anchor" (anchored to `anchorItem`)
    property string edge: "center"
    property Item anchorItem: null
    property real panelWidth: Math.round(420 * Theme.fontScale)
    property real maxHeight: 0
    property bool showTopDivider: true
    property bool handlesTab: false
    property bool dim: false
    property real bodyPad: Theme.menuPadding
    default property alias content: bodyCol.data

    readonly property string menuId: menuName !== "" ? PopupService.makeId(menuName, screenName) : ""
    readonly property bool isOpen: PopupService.isOpen(menuId)
    readonly property real barBottom: Theme.barOuterHeight
    readonly property bool _floating: Theme.floatingDrawers
    readonly property real _floatGap: popup._floating ? Theme.floatingGap : 0
    readonly property real _barGap: popup._floating ? Theme.drawerBarGap : 0
    readonly property bool _dockCutout: popup.isOpen && !popup.dim && popup.screenName !== ""
                                        && DockService.shownOnScreen(popup.screenName)
    readonly property real _ear: popup._floating ? 0 : Theme.earRadius
    readonly property real _clampedWidth: stage.width > 0
        ? Math.min(popup.panelWidth, Math.max(220, stage.width - (popup._floating
            ? (popup._floatGap * 2)
            : ((popup.edge === "center" || popup.edge === "anchor") ? Math.max(_ear * 2 + 12, 16) : _ear + 8))))
        : popup.panelWidth
    readonly property real _bottomReserve: popup._dockCutout ? DockService.reservedBottom + 8 : Math.round(16 * Theme.scale)
    readonly property real _availHeight: stage.height > 0 ? Math.max(120, stage.height - popup._bottomReserve - popup._barGap) : 800
    readonly property real _targetMaxH: popup.maxHeight > 0 ? Math.min(popup.maxHeight, popup._availHeight) : popup._availHeight

    property real _anchorCenterX: 0
    property bool _hasAnchorPos: false

    function _updateAnchor() {
        if (popup.edge !== "anchor" || !popup.anchorItem) {
            popup._hasAnchorPos = false;
            return;
        }
        popup._anchorCenterX = popup.anchorItem.mapToItem(null, popup.anchorItem.width / 2, 0).x;
        popup._hasAnchorPos = true;
    }

    function toggle() { if (menuId !== "") PopupService.toggle(menuId); }
    function open() { if (menuId !== "") PopupService.open(menuId); }
    function close() { PopupService.closeIf(menuId); }
    function focusPanel() { drawerWrap.forceActiveFocus(); }

    signal closed()
    signal tabRequested(bool backwards)

    screen: popup.barWindow?.screen ?? null
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: false

    mask: Region {
        item: popup.isOpen ? catcher : null
        Region {
            x: popup._dockCutout ? Math.round((popup.width - DockService.pillWidth) / 2) - 4 : 0
            y: popup._dockCutout ? (Theme.barAtBottom ? 0 : Math.max(0, Math.round(popup.height - DockService.pillHeight) - 4)) : 0
            width: popup._dockCutout ? DockService.pillWidth + 8 : 0
            height: popup._dockCutout ? DockService.pillHeight + 8 : 0
            intersection: Intersection.Subtract
        }
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "abricos-drawer"
    WlrLayershell.keyboardFocus: popup.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    function _syncOpen() {
        if (popup.isOpen) {
            popup._updateAnchor();
            closeAnim.stop();
            popup.visible = true;
            if (Theme.animEnabled && Theme.durDrawerOpen > 0) openAnim.restart();
            else { openAnim.stop(); drawerWrap.openProgress = 1; }
            drawerWrap.forceActiveFocus();
            focusTimer.restart();
        } else {
            focusTimer.stop();
            openAnim.stop();
            if (Theme.animEnabled && Theme.durDrawerClose > 0 && popup.visible) closeAnim.restart();
            else { closeAnim.stop(); drawerWrap.openProgress = 0; popup.visible = false; popup.closed(); }
        }
    }

    Component.onCompleted: if (popup.isOpen) popup._syncOpen()
    Component.onDestruction: PopupService.closeIf(popup.menuId)
    onIsOpenChanged: popup._syncOpen()
    onAnchorItemChanged: if (popup.edge === "anchor" && (popup.isOpen || popup.visible)) popup._updateAnchor()
    onEdgeChanged: if (popup.edge === "anchor" && (popup.isOpen || popup.visible)) popup._updateAnchor()

    Connections {
        target: popup.edge === "anchor" ? popup.anchorItem : null
        function onXChanged() { if (popup.isOpen || popup.visible) popup._updateAnchor(); }
        function onWidthChanged() { if (popup.isOpen || popup.visible) popup._updateAnchor(); }
    }

    Timer {
        id: focusTimer
        interval: 50
        onTriggered: if (popup.isOpen && popup.visible) drawerWrap.forceActiveFocus()
    }

    NumberAnimation {
        id: openAnim; target: drawerWrap; property: "openProgress"; to: 1
        duration: Theme.durDrawerOpen; easing.type: Easing.OutCubic
    }
    NumberAnimation {
        id: closeAnim; target: drawerWrap; property: "openProgress"; to: 0
        duration: Theme.durDrawerClose; easing.type: Easing.InCubic
        onFinished: { if (!popup.isOpen) { popup.visible = false; popup.closed(); } }
    }

    Rectangle {
        id: catcher
        anchors.fill: parent
        anchors.topMargin: Theme.barAtBottom ? 0 : popup.barBottom
        anchors.bottomMargin: Theme.barAtBottom ? popup.barBottom : 0
        color: popup.dim ? Qt.alpha(Theme.backdropDim, Theme.backdropDim.a * drawerWrap.openProgress) : "transparent"
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: popup.close() }
    }

    Item {
        id: stage
        anchors.fill: parent
        anchors.topMargin: Theme.barAtBottom ? 0 : popup.barBottom
        anchors.bottomMargin: Theme.barAtBottom ? popup.barBottom : 0
        clip: true
        onWidthChanged: if (popup.edge === "anchor" && (popup.isOpen || popup.visible)) popup._updateAnchor()

        FocusScope {
            id: drawerWrap

            property real openProgress: 0

            readonly property real naturalHeight: bodyCol.implicitHeight + popup.bodyPad * 2 + (!popup._floating && popup.showTopDivider ? 2 : 0)
            width: popup._clampedWidth
            height: Math.min(naturalHeight, popup._targetMaxH)
            onWidthChanged: if (popup.edge === "anchor" && (popup.isOpen || popup.visible)) popup._updateAnchor()
            x: {
                if (popup.edge === "left") return Math.round(popup._floatGap);
                if (popup.edge === "right") return Math.round(stage.width - width - popup._floatGap);
                if (popup.edge === "anchor" && popup.anchorItem) {
                    const margin = Math.max(popup._ear, popup._floatGap, 8);
                    const maxX = Math.max(margin, stage.width - width - margin);
                    const centerX = popup._hasAnchorPos
                        ? popup._anchorCenterX
                        : popup.anchorItem.mapToItem(null, popup.anchorItem.width / 2, 0).x;
                    return Math.round(Math.max(margin, Math.min(centerX - width / 2, maxX)));
                }
                return Math.round((stage.width - width) / 2);
            }
            y: Theme.barAtBottom
                ? (stage.height - (height + popup._barGap) * openProgress)
                : (-height + (height + popup._barGap) * openProgress)
            opacity: 1
            focus: true

            Shortcut {
                sequence: "Escape"
                context: Qt.ApplicationShortcut
                enabled: popup.isOpen && popup.visible && !KeybindService.capturing
                onActivated: popup.close()
            }

            Connections {
                target: drawerWrap.Window.window
                enabled: popup.isOpen
                function onActiveChanged() {
                    if (drawerWrap.Window.window && drawerWrap.Window.window.active && popup.isOpen)
                        drawerWrap.forceActiveFocus();
                }
            }

            Keys.onEscapePressed: event => {
                if (KeybindService.capturing) { event.accepted = false; return; }
                popup.close();
            }
            Keys.onTabPressed: event => {
                if (KeybindService.capturing) { event.accepted = false; return; }
                if (popup.handlesTab) { event.accepted = true; popup.tabRequested(false); }
            }
            Keys.onBacktabPressed: event => {
                if (KeybindService.capturing) { event.accepted = false; return; }
                if (popup.handlesTab) { event.accepted = true; popup.tabRequested(true); }
            }

            // Left concave ear (connected mode only; sits cleanly outside bg with zero alpha overlap)
            ConcaveCorner {
                visible: !popup._floating && popup.edge !== "left" && Theme.earRadius > 0
                corner: Theme.barAtBottom ? "bottom-right" : "top-right"
                radius: Theme.earRadius
                fillColor: bg.color
                x: -width
                y: Theme.barAtBottom ? (bg.height - height) : 0
            }

            // Right concave ear (connected mode only; sits cleanly outside bg with zero alpha overlap)
            ConcaveCorner {
                visible: !popup._floating && popup.edge !== "right" && Theme.earRadius > 0
                corner: Theme.barAtBottom ? "bottom-left" : "top-left"
                radius: Theme.earRadius
                fillColor: bg.color
                x: bg.width
                y: Theme.barAtBottom ? (bg.height - height) : 0
            }

            Rectangle {
                id: bg
                anchors.fill: parent
                color: Theme.drawerBg
                topLeftRadius: popup._floating ? Theme.drawerRadius : (Theme.barAtBottom ? (popup.edge === "left" ? 0 : Theme.drawerRadius) : 0)
                topRightRadius: popup._floating ? Theme.drawerRadius : (Theme.barAtBottom ? (popup.edge === "right" ? 0 : Theme.drawerRadius) : 0)
                bottomLeftRadius: popup._floating ? Theme.drawerRadius : (Theme.barAtBottom ? 0 : (popup.edge === "left" ? 0 : Theme.drawerRadius))
                bottomRightRadius: popup._floating ? Theme.drawerRadius : (Theme.barAtBottom ? 0 : (popup.edge === "right" ? 0 : Theme.drawerRadius))
                border.width: popup._floating ? Math.max(1, Theme.thinBorderWidth) : 0
                border.color: Theme.menuBorder
                clip: true

                Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durNormal } }

                // Consume pointer events inside the drawer so clicks never fall through to catcher.
                MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

                Rectangle {
                    id: topHairline
                    visible: !popup._floating && popup.showTopDivider
                    anchors.top: Theme.barAtBottom ? undefined : parent.top
                    anchors.bottom: Theme.barAtBottom ? parent.bottom : undefined
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: popup.bodyPad
                    anchors.rightMargin: popup.bodyPad
                    height: 1
                    color: Theme.border
                    opacity: 0.75
                }

                ColumnLayout {
                    id: bodyCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: popup.bodyPad + (!Theme.barAtBottom && !popup._floating && popup.showTopDivider ? 1 : 0)
                    anchors.leftMargin: popup.bodyPad
                    anchors.rightMargin: popup.bodyPad
                    spacing: Theme.menuSpacing
                }
            }
        }
    }
}
