import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"
import "settings"

// Left attached Bar Settings template drawer (triggered by clicking the Arch icon).
// Shares the same top DrawerTabBar and directional slide transitions as StartMenu.
AttachedDrawer {
    id: root

    readonly property var tabOrder: ["general", "theme", "layout", "notifications", "system"]
    readonly property var navItems: [
        { id: "general",       label: "General", icon: "settings" },
        { id: "theme",         label: "Theme",   icon: "paintbrush" },
        { id: "layout",        label: "Layout",  icon: "dock" },
        { id: "notifications", label: "Notifs",  icon: "bell" },
        { id: "system",        label: "System",  icon: "cpu" }
    ]

    property string activeTab: root.tabOrder.indexOf(PopupService.settingsTab) >= 0 ? PopupService.settingsTab : "general"
    property int _slideDir: 0

    readonly property real maxBodyHeight: Math.max(Math.round(220 * Theme.fontScale),
        (root.barWindow?.screen?.height ?? 1080) - Theme.barOuterHeight - DockService.reservedBottom - Math.round(110 * Theme.fontScale))

    edge: "left"
    panelWidth: Math.round(415 * Theme.fontScale)
    handlesTab: true
    showTopDivider: false
    bodyPad: Math.round(Theme.menuPadding * 0.85)

    function switchTab(tabId) {
        if (tabId === root.activeTab) return;
        const fromIdx = root.tabOrder.indexOf(root.activeTab);
        const toIdx = root.tabOrder.indexOf(tabId);
        root._slideDir = (fromIdx >= 0 && toIdx >= 0) ? (toIdx > fromIdx ? 1 : -1) : 0;
        root.activeTab = tabId;
        PopupService.settingsTab = tabId;
        bodyFlick.contentY = 0;
    }

    function cycleTab(delta) {
        const n = root.tabOrder.length;
        const cur = root.tabOrder.indexOf(root.activeTab);
        root._slideDir = delta >= 0 ? 1 : -1;
        const next = root.tabOrder[cur >= 0 ? (cur + delta + n) % n : 0];
        root.activeTab = next;
        PopupService.settingsTab = next;
        bodyFlick.contentY = 0;
    }

    function _playEnter() {
        enterAnim.stop();
        pageLoader.opacity = 1;
        if (!root.isOpen || root._slideDir === 0 || !Theme.animEnabled) { pageLoader.slideX = 0; return; }
        pageLoader.slideX = root._slideDir * Math.round(22 * Theme.fontScale);
        enterAnim.restart();
    }

    function _componentFor(tabId) {
        const map = { theme: themeComp, layout: layoutComp, notifications: notifComp, system: systemComp };
        return map[tabId] ?? generalComp;
    }

    onTabRequested: backwards => root.cycleTab(backwards ? -1 : 1)
    onActiveTabChanged: if (root.isOpen && root.activeTab === "theme") ThemePresets.reload()
    onIsOpenChanged: {
        if (isOpen) {
            root._slideDir = 0;
            root.activeTab = root.tabOrder.indexOf(PopupService.settingsTab) >= 0 ? PopupService.settingsTab : "general";
            if (root.activeTab === "theme") ThemePresets.reload();
        }
    }

    NumberAnimation {
        id: enterAnim
        target: pageLoader; property: "slideX"; to: 0
        duration: Theme.durNormal; easing.type: Theme.easing
    }

    DrawerTabBar {
        model: root.navItems
        activeTab: root.activeTab
        compact: true
        onTabSelected: tabId => root.switchTab(tabId)
    }

    Flickable {
        id: bodyFlick
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(pageLoader.item ? pageLoader.item.implicitHeight : 0, root.maxBodyHeight)
        contentWidth: width
        contentHeight: pageLoader.item ? pageLoader.item.implicitHeight : 0
        interactive: contentHeight > height
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Loader {
            id: pageLoader
            property real slideX: 0
            width: bodyFlick.width
            active: true
            sourceComponent: root._componentFor(root.activeTab)
            transform: Translate { x: pageLoader.slideX }
            onLoaded: root._playEnter()
        }
    }

    Component { id: generalComp; GeneralTab {} }
    Component { id: themeComp;   ThemeTab {} }
    Component { id: layoutComp;  LayoutTab {} }
    Component { id: notifComp;   NotificationsTab {} }
    Component { id: systemComp;  SystemTab {} }
}
