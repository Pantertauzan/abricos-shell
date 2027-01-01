import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services"

// Centered or anchored modal overlay PanelWindow (used for PowerOverlay, LauncherMenu, ClipboardMenu, TrayMenu).
PanelWindow {
    id: popup

    property string menuName: ""
    property string screenName: ""
    property Item anchorItem: null
    property var barWindow: null
    property real panelWidth: Theme.menuWidth
    property real topOffset: Theme.menuGap
    property int align: Qt.AlignHCenter
    property bool centered: false
    property bool dim: false
    property int panelBorderWidth: Theme.thinBorderWidth
    default property alias content: column.data

    readonly property string menuId: menuName !== "" ? PopupService.makeId(menuName, screenName) : ""
    readonly property bool isOpen: PopupService.isOpen(menuId)
    readonly property real barBottom: Theme.barOuterHeight

    function toggle() { if (menuId !== "") PopupService.toggle(menuId); }
    function open() { if (menuId !== "") PopupService.open(menuId); }
    function close() { PopupService.closeIf(menuId); }
    function focusPanel() { panel.forceActiveFocus(); }

    property real _anchorLeft: 0
    property real _anchorWidth: 0
    function _place() {
        if (!popup.anchorItem) return;
        popup._anchorLeft = popup.anchorItem.mapToItem(null, 0, 0).x;
        popup._anchorWidth = popup.anchorItem.width;
    }
    onAnchorItemChanged: if (popup.isOpen) popup._place()

    readonly property real _clampedWidth: popup.width > 0
        ? Math.min(popup.panelWidth, Math.max(200, popup.width - Math.round(24 * Theme.scale)))
        : popup.panelWidth
    readonly property real _panelX: {
        const w = popup.width, pw = popup._clampedWidth, m = Math.round(10 * Theme.scale);
        let x;
        if (popup.centered) x = (w - pw) / 2;
        else if (popup.align === Qt.AlignLeft) x = popup._anchorLeft;
        else if (popup.align === Qt.AlignRight) x = popup._anchorLeft + popup._anchorWidth - pw;
        else x = popup._anchorLeft + popup._anchorWidth / 2 - pw / 2;
        return Math.round(Math.max(m, Math.min(x, w - pw - m)));
    }

    screen: popup.barWindow?.screen ?? null
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: false
    mask: Region { item: popup.isOpen ? catcher : null }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "abricos-overlay"
    WlrLayershell.keyboardFocus: popup.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property bool customEscape: false
    signal closed()
    signal escapeRequested()

    function _syncOpen() {
        if (popup.isOpen) {
            popup._place(); closeAnim.stop(); popup.visible = true;
            if (Theme.animEnabled) openAnim.restart();
            else { openAnim.stop(); panel.openProgress = 1; }
            panel.forceActiveFocus();
            focusTimer.restart();
        } else {
            focusTimer.stop();
            openAnim.stop();
            if (Theme.animEnabled && popup.visible) closeAnim.restart();
            else { closeAnim.stop(); panel.openProgress = 0; popup.visible = false; popup.closed(); }
        }
    }

    Component.onCompleted: if (popup.isOpen) popup._syncOpen()
    Component.onDestruction: PopupService.closeIf(popup.menuId)
    onIsOpenChanged: popup._syncOpen()

    Timer {
        id: focusTimer
        interval: 50
        onTriggered: if (popup.isOpen && popup.visible) panel.forceActiveFocus()
    }

    NumberAnimation {
        id: openAnim; target: panel; property: "openProgress"; to: 1
        duration: Theme.durNormal; easing.type: Theme.easing
    }
    NumberAnimation {
        id: closeAnim; target: panel; property: "openProgress"; to: 0
        duration: Theme.durFast; easing.type: Easing.InCubic
        onFinished: { if (!popup.isOpen) { popup.visible = false; popup.closed(); } }
    }

    Rectangle {
        id: catcher
        anchors.fill: parent
        anchors.topMargin: Theme.barAtBottom ? 0 : popup.barBottom
        anchors.bottomMargin: Theme.barAtBottom ? popup.barBottom : 0
        color: popup.dim ? Qt.alpha(Theme.backdropDim, Theme.backdropDim.a * panel.openProgress) : "transparent"
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: popup.close() }
    }

    FocusScope {
        id: panel
        property real openProgress: 0

        readonly property real naturalHeight: column.implicitHeight + Theme.menuPadding * 2
        readonly property real availH: popup.height > 0
            ? Math.max(80, popup.height - popup.barBottom - popup.topOffset - Math.round(16 * Theme.scale))
            : naturalHeight
        readonly property real clampedH: Math.min(naturalHeight, availH)
        x: popup._panelX
        y: popup.centered
            ? Math.round(Math.max(
                Theme.barAtBottom ? Math.round(16 * Theme.scale) : popup.barBottom + popup.topOffset,
                (popup.height - clampedH) * 0.42))
            : (Theme.barAtBottom
                ? Math.round(Math.max(Math.round(16 * Theme.scale), popup.height - popup.barBottom - popup.topOffset - clampedH))
                : popup.barBottom + popup.topOffset)
        width: popup._clampedWidth
        height: clampedH
        opacity: openProgress
        scale: 0.96 + 0.04 * openProgress
        transformOrigin: popup.centered ? Item.Center : (Theme.barAtBottom ? Item.Bottom : Item.Top)
        focus: true

        Shortcut {
            sequence: "Escape"
            context: Qt.ApplicationShortcut
            enabled: popup.isOpen && popup.visible
            onActivated: {
                if (popup.customEscape) popup.escapeRequested();
                else popup.close();
            }
        }

        Connections {
            target: panel.Window.window
            enabled: popup.isOpen
            function onActiveChanged() {
                if (panel.Window.window && panel.Window.window.active && popup.isOpen)
                    panel.forceActiveFocus();
            }
        }

        Keys.onEscapePressed: {
            if (popup.customEscape) popup.escapeRequested();
            else popup.close();
        }

        Rectangle {
            id: bg
            anchors.fill: parent
            radius: Theme.menuRadius
            color: Theme.drawerBg
            border.width: popup.panelBorderWidth
            border.color: Theme.menuBorder
            clip: true
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
            ColumnLayout {
                id: column
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                anchors.margins: Theme.menuPadding
                spacing: Theme.menuSpacing
            }
        }
    }
}
