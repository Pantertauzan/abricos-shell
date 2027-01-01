import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services"
import "../components"
import "settings"

// Centered, draggable Quicky Settings window (opened by clicking the Arch icon or Super+Escape).
// Uses a left sidebar navigation rail so additional settings sections can be added cleanly.
PanelWindow {
    id: popup

    property string menuName: ""
    property string screenName: ""
    property var barWindow: null

    readonly property string menuId: menuName !== "" ? PopupService.makeId(menuName, screenName) : ""
    readonly property bool isOpen: PopupService.isOpen(menuId)
    readonly property real barBottom: Theme.barOuterHeight

    readonly property var tabOrder: ["general", "theme", "layout", "notifications", "system"]
    readonly property var navItems: [
        { id: "general",       label: "General",       icon: "settings" },
        { id: "theme",         label: "Theme",         icon: "paintbrush" },
        { id: "layout",        label: "Layout",        icon: "dock" },
        { id: "notifications", label: "Notifications", icon: "bell" },
        { id: "system",        label: "System",        icon: "cpu" }
    ]

    property string activeTab: popup.tabOrder.indexOf(PopupService.settingsTab) >= 0 ? PopupService.settingsTab : "general"
    property int _slideDir: 0
    property real _dragX: 0
    property real _dragY: 0

    readonly property string activeTabLabel: {
        for (let i = 0; i < popup.navItems.length; i++) {
            if (popup.navItems[i].id === popup.activeTab)
                return popup.navItems[i].label;
        }
        return "Settings";
    }

    readonly property real _edgeMargin: Math.round(12 * Theme.scale)
    readonly property real _winW: popup.width > 0
        ? Math.min(Math.round(740 * Theme.fontScale), Math.max(440, popup.width - popup._edgeMargin * 2))
        : Math.round(740 * Theme.fontScale)
    readonly property real _availH: popup.height > 0
        ? Math.max(320, popup.height - popup.barBottom - popup._edgeMargin * 2)
        : Math.round(560 * Theme.fontScale)
    readonly property real _winH: Math.min(Math.round(560 * Theme.fontScale), popup._availH)

    readonly property real _minX: popup._edgeMargin
    readonly property real _maxX: popup.width > 0
        ? Math.max(popup._minX, popup.width - popup._winW - popup._edgeMargin)
        : popup._minX
    readonly property real _minY: Theme.barAtBottom ? popup._edgeMargin : (popup.barBottom + popup._edgeMargin)
    readonly property real _maxY: popup.height > 0
        ? Math.max(popup._minY, (Theme.barAtBottom ? (popup.height - popup.barBottom) : popup.height) - popup._winH - popup._edgeMargin)
        : popup._minY
    readonly property real _baseX: popup.width > 0 ? Math.round((popup.width - popup._winW) / 2) : popup._minX
    readonly property real _baseY: Math.round(popup._minY + Math.max(0, (popup._maxY - popup._minY) / 2))

    function toggle() { if (menuId !== "") PopupService.toggle(menuId); }
    function open() { if (menuId !== "") PopupService.open(menuId); }
    function close() { PopupService.closeIf(menuId); }
    function focusPanel() { winPanel.forceActiveFocus(); }

    function switchTab(tabId) {
        if (tabId === popup.activeTab) return;
        const fromIdx = popup.tabOrder.indexOf(popup.activeTab);
        const toIdx = popup.tabOrder.indexOf(tabId);
        popup._slideDir = (fromIdx >= 0 && toIdx >= 0) ? (toIdx > fromIdx ? 1 : -1) : 0;
        popup.activeTab = tabId;
        PopupService.settingsTab = tabId;
        bodyFlick.contentY = 0;
    }

    function cycleTab(delta) {
        const n = popup.tabOrder.length;
        const cur = popup.tabOrder.indexOf(popup.activeTab);
        popup._slideDir = delta >= 0 ? 1 : -1;
        const next = popup.tabOrder[cur >= 0 ? (cur + delta + n) % n : 0];
        popup.activeTab = next;
        PopupService.settingsTab = next;
        bodyFlick.contentY = 0;
    }

    function _playEnter() {
        enterAnim.stop();
        if (!popup.isOpen || popup._slideDir === 0 || !Theme.animEnabled) {
            pageLoader.slideY = 0;
            return;
        }
        pageLoader.slideY = popup._slideDir * Math.round(16 * Theme.fontScale);
        enterAnim.restart();
    }

    function _componentFor(tabId) {
        const map = { theme: themeComp, layout: layoutComp, notifications: notifComp, system: systemComp };
        return map[tabId] ?? generalComp;
    }

    function _syncOpen() {
        if (popup.isOpen) {
            closeAnim.stop();
            popup._slideDir = 0;
            popup._dragX = 0;
            popup._dragY = 0;
            popup.activeTab = popup.tabOrder.indexOf(PopupService.settingsTab) >= 0 ? PopupService.settingsTab : "general";
            if (popup.activeTab === "theme") ThemePresets.reload();
            SystemInfoService.refresh();
            popup.visible = true;
            if (Theme.animEnabled) openAnim.restart();
            else { openAnim.stop(); winPanel.openProgress = 1; }
            winPanel.forceActiveFocus();
            focusTimer.restart();
        } else {
            focusTimer.stop();
            openAnim.stop();
            if (Theme.animEnabled && popup.visible) closeAnim.restart();
            else { closeAnim.stop(); winPanel.openProgress = 0; popup.visible = false; popup.closed(); }
        }
    }

    signal closed()

    screen: popup.barWindow?.screen ?? null
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: false
    mask: Region { item: popup.isOpen ? catcher : null }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quicky-overlay"
    WlrLayershell.keyboardFocus: popup.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Component.onCompleted: if (popup.isOpen) popup._syncOpen()
    Component.onDestruction: PopupService.closeIf(popup.menuId)
    onIsOpenChanged: popup._syncOpen()
    onActiveTabChanged: if (popup.isOpen && popup.activeTab === "theme") ThemePresets.reload()

    Timer {
        id: focusTimer
        interval: 50
        onTriggered: if (popup.isOpen && popup.visible) winPanel.forceActiveFocus()
    }

    NumberAnimation {
        id: openAnim
        target: winPanel; property: "openProgress"; to: 1
        duration: Theme.durFast; easing.type: Theme.easing
    }
    NumberAnimation {
        id: closeAnim
        target: winPanel; property: "openProgress"; to: 0
        duration: Theme.durFast; easing.type: Easing.InCubic
        onFinished: { if (!popup.isOpen) { popup.visible = false; popup.closed(); } }
    }
    NumberAnimation {
        id: enterAnim
        target: pageLoader; property: "slideY"; to: 0
        duration: Theme.durNormal; easing.type: Theme.easing
    }

    Rectangle {
        id: catcher
        anchors.fill: parent
        anchors.topMargin: Theme.barAtBottom ? 0 : popup.barBottom
        anchors.bottomMargin: Theme.barAtBottom ? popup.barBottom : 0
        color: "transparent"
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: popup.close()
        }
    }

    FocusScope {
        id: winPanel
        property real openProgress: 0

        x: Math.round(Math.max(popup._minX, Math.min(popup._maxX, popup._baseX + popup._dragX)))
        y: Math.round(Math.max(popup._minY, Math.min(popup._maxY, popup._baseY + popup._dragY)))
        width: popup._winW
        height: popup._winH
        scale: Theme.animEnabled ? (0.96 + 0.04 * openProgress) : 1.0
        opacity: Theme.animEnabled ? openProgress : (openProgress > 0 ? 1.0 : 0.0)
        transformOrigin: Item.Center
        focus: true

        Shortcut {
            sequence: "Escape"
            context: Qt.ApplicationShortcut
            enabled: popup.isOpen && popup.visible && !KeybindService.capturing
            onActivated: popup.close()
        }

        Connections {
            target: winPanel.Window.window
            enabled: popup.isOpen
            function onActiveChanged() {
                if (winPanel.Window.window && winPanel.Window.window.active && popup.isOpen)
                    winPanel.forceActiveFocus();
            }
        }

        Keys.onEscapePressed: event => {
            if (KeybindService.capturing) return;
            popup.close();
            event.accepted = true;
        }
        Keys.onTabPressed: event => {
            if (KeybindService.capturing) return;
            popup.cycleTab(1);
            event.accepted = true;
        }
        Keys.onBacktabPressed: event => {
            if (KeybindService.capturing) return;
            popup.cycleTab(-1);
            event.accepted = true;
        }

        Rectangle {
            id: frame
            readonly property real borderW: Math.max(1, Theme.thinBorderWidth)
            readonly property real innerR: Math.max(0, Theme.drawerRadius - borderW)

            anchors.fill: parent
            radius: Theme.drawerRadius
            color: Theme.drawerBg

            // Swallow clicks inside the settings window so catcher never dismisses it.
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: frame.borderW
                spacing: 0

                // ── Draggable Titlebar ──────────────────────────────────────
                Rectangle {
                    id: titleBar
                    Layout.fillWidth: true
                    implicitHeight: Math.round(44 * Theme.fontScale)
                    topLeftRadius: frame.innerR
                    topRightRadius: frame.innerR
                    bottomLeftRadius: 0
                    bottomRightRadius: 0
                    color: Theme.cardBg

                    MouseArea {
                        id: dragArea
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        property point startPos: Qt.point(0, 0)
                        property real startOffsetX: 0
                        property real startOffsetY: 0

                        onPressed: mouse => {
                            startPos = dragArea.mapToItem(popup.contentItem, mouse.x, mouse.y);
                            startOffsetX = winPanel.x - popup._baseX;
                            startOffsetY = winPanel.y - popup._baseY;
                        }
                        onPositionChanged: mouse => {
                            if (!pressed) return;
                            const cur = dragArea.mapToItem(popup.contentItem, mouse.x, mouse.y);
                            const nextX = startOffsetX + (cur.x - startPos.x);
                            const nextY = startOffsetY + (cur.y - startPos.y);
                            popup._dragX = Math.max(popup._minX - popup._baseX, Math.min(popup._maxX - popup._baseX, nextX));
                            popup._dragY = Math.max(popup._minY - popup._baseY, Math.min(popup._maxY - popup._baseY, nextY));
                        }
                        onDoubleClicked: {
                            popup._dragX = 0;
                            popup._dragY = 0;
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.menuPadding * 1.1)
                        anchors.rightMargin: Math.round(Theme.menuPadding * 0.85)
                        spacing: Math.round(8 * Theme.fontScale)

                        ThemedIcon {
                            name: "arch"
                            size: Math.round(Theme.menuIconSize * 1.05)
                            color: Theme.accent
                        }

                        StyledText {
                            text: "Quicky Settings"
                            font.weight: Font.Bold
                            font.pixelSize: Theme.menuFontSize
                        }

                        StyledText {
                            text: "·"
                            dim: true
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: popup.activeTabLabel
                            dim: true
                            elide: Text.ElideRight
                        }

                        CircleIconButton {
                            icon: "close"
                            size: Math.round(28 * Theme.fontScale)
                            onClicked: popup.close()
                        }
                    }

                }

                // ── Main Split: Left Sidebar Tabs + Right Content Pane ──────
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    Rectangle {
                        id: sidebar
                        Layout.preferredWidth: Math.round(196 * Theme.fontScale)
                        Layout.fillHeight: true
                        topLeftRadius: 0
                        topRightRadius: 0
                        bottomLeftRadius: frame.innerR
                        bottomRightRadius: 0
                        color: Theme.cardBg

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: Math.round(Theme.menuPadding * 0.85)
                            spacing: Math.round(10 * Theme.fontScale)

                            // Compact M3 / DankMaterialShell-style user profile header
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Math.round(9 * Theme.fontScale)

                                Rectangle {
                                    implicitWidth: Math.round(34 * Theme.fontScale)
                                    implicitHeight: implicitWidth
                                    radius: implicitHeight / 2
                                    color: Theme.surface

                                    ThemedIcon {
                                        anchors.centerIn: parent
                                        name: "arch"
                                        size: Math.round(17 * Theme.fontScale)
                                        color: Theme.accent
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    StyledText {
                                        Layout.fillWidth: true
                                        text: {
                                            const raw = String(SystemInfoService.userHost || Quickshell.env("USER") || "user");
                                            const i = raw.indexOf("@");
                                            return i > 0 ? raw.slice(0, i) : raw;
                                        }
                                        font.pixelSize: Theme.menuFontSizeSmall
                                        font.weight: Font.Bold
                                        elide: Text.ElideRight
                                    }

                                    StyledText {
                                        Layout.fillWidth: true
                                        text: SystemInfoService.os || "Linux"
                                        font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
                                        dim: true
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            Flickable {
                                id: navFlick
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                contentWidth: width
                                contentHeight: navCol.implicitHeight
                                interactive: contentHeight > height
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                ColumnLayout {
                                    id: navCol
                                    width: navFlick.width
                                    spacing: Math.round(4 * Theme.fontScale)

                                    Repeater {
                                        model: popup.navItems

                                        delegate: Rectangle {
                                            id: navBtn
                                            required property var modelData
                                            readonly property bool selected: popup.activeTab === modelData.id

                                            Layout.fillWidth: true
                                            implicitHeight: Math.round(38 * Theme.fontScale)
                                            radius: implicitHeight / 2
                                            color: navBtn.selected
                                                 ? (navMouse.containsMouse ? Qt.lighter(Theme.badgeFill, 1.08) : Theme.badgeFill)
                                                 : (navMouse.containsMouse ? Theme.surfaceHover : "transparent")
                                            scale: navMouse.pressed ? 0.98 : 1.0

                                            Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
                                            Behavior on scale { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing } }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: Math.round(13 * Theme.fontScale)
                                                anchors.rightMargin: Math.round(12 * Theme.fontScale)
                                                spacing: Math.round(9 * Theme.fontScale)

                                                ThemedIcon {
                                                    name: navBtn.modelData.icon
                                                    size: Math.round(Theme.menuIconSize * 0.95)
                                                    color: navBtn.selected ? Theme.badgeFg : Theme.accent
                                                }

                                                StyledText {
                                                    Layout.fillWidth: true
                                                    text: navBtn.modelData.label
                                                    font.pixelSize: Theme.menuFontSizeSmall
                                                    font.weight: navBtn.selected ? Font.Bold : Theme.fontWeight
                                                    color: navBtn.selected ? Theme.badgeFg : Theme.text
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            MouseArea {
                                                id: navMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: popup.switchTab(navBtn.modelData.id)
                                            }
                                        }
                                    }
                                }
                            }

                            // Borderless pill live layout status badge at bottom of sidebar.
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: Math.round(28 * Theme.fontScale)
                                radius: implicitHeight / 2
                                color: Theme.surface
                                border.width: 0

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Math.round(12 * Theme.fontScale)
                                    anchors.rightMargin: Math.round(12 * Theme.fontScale)
                                    spacing: Math.round(6 * Theme.fontScale)

                                    Rectangle {
                                        implicitWidth: Math.round(7 * Theme.fontScale)
                                        implicitHeight: implicitWidth
                                        radius: implicitWidth / 2
                                        color: MangoService.available ? Theme.badgeFill : Theme.textFaint
                                    }

                                    StyledText {
                                        Layout.fillWidth: true
                                        text: MangoService.isStacking ? "Stacking" : (MangoService.available ? "Tiling" : "Mango")
                                        font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
                                        dim: true
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Flickable {
                            id: bodyFlick
                            anchors.fill: parent
                            anchors.margins: Math.round(Theme.menuPadding * 0.9)
                            contentWidth: width
                            contentHeight: pageLoader.item ? pageLoader.item.implicitHeight : 0
                            interactive: contentHeight > height
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            Loader {
                                id: pageLoader
                                property real slideY: 0
                                width: bodyFlick.width
                                active: true
                                sourceComponent: popup._componentFor(popup.activeTab)
                                transform: Translate { y: pageLoader.slideY }
                                onLoaded: popup._playEnter()
                            }
                        }
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: frame.radius
                color: "transparent"
                border.width: frame.borderW
                border.color: Theme.menuBorder
                z: 10
            }
        }
    }

    Component { id: generalComp; GeneralTab {} }
    Component { id: themeComp;   ThemeTab {} }
    Component { id: layoutComp;  LayoutTab {} }
    Component { id: notifComp;   NotificationsTab {} }
    Component { id: systemComp;  SystemTab {} }
}
