import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"
import "start"

// Centered Start Menu attached drawer.
// Uses the Image-4 top horizontal icon+label tab bar with the exact mirrored legacy tab order:
//   Dashboard | Wi-Fi | Sound | Bluetooth | Notifications | Display | Theme | Apps   [Power]
AttachedDrawer {
    id: root

    readonly property var tabOrder: ["home", "wifi", "sound", "bluetooth", "notifications", "display", "theme", "apps"]
    readonly property var navItems: [
        { id: "home",          label: "Dashboard",     icon: "dashboard" },
        { id: "wifi",          label: "Wi-Fi",         icon: "wifi" },
        { id: "sound",         label: "Sound",         icon: "speaker" },
        { id: "bluetooth",     label: "Bluetooth",     icon: "bluetooth" },
        { id: "notifications", label: "Notifications", icon: "bell", badgeDot: NotificationService.history.length > 0 },
        { id: "display",       label: "Display",       icon: "monitor" },
        { id: "theme",         label: "Theme",         icon: "paintbrush" },
        { id: "apps",          label: "Apps",          icon: "apps" }
    ]

    property string activeTab: PopupService.startTab || "home"
    property int _slideDir: 0
    property bool _morphReady: false
    property bool _holding: false
    property bool _netHolding: false
    property bool _btHolding: false
    property bool _audioHolding: false
    property bool _statsHolding: false
    property bool _mediaHolding: false

    edge: "center"
    panelWidth: Math.round(780 * Theme.fontScale)
    handlesTab: true
    showTopDivider: false
    bodyPad: Math.round(Theme.menuPadding * 0.9)

    function switchTab(tabId) {
        const nextId = tabId === "dock" ? "apps" : tabId;
        if (nextId === root.activeTab) return;
        const fromIdx = root.tabOrder.indexOf(root.activeTab);
        const toIdx = root.tabOrder.indexOf(nextId);
        root._slideDir = (fromIdx >= 0 && toIdx >= 0) ? (toIdx > fromIdx ? 1 : -1) : 0;
        root.activeTab = nextId;
        PopupService.startTab = nextId;
    }

    function cycleTab(delta) {
        const n = root.tabOrder.length;
        const cur = root.tabOrder.indexOf(root.activeTab);
        root._slideDir = delta >= 0 ? 1 : -1;
        const next = root.tabOrder[cur >= 0 ? (cur + delta + n) % n : 0];
        root.activeTab = next;
        PopupService.startTab = next;
    }

    function _playPageEnter() {
        pageEnterAnim.stop();
        if (!root.isOpen || root._slideDir === 0 || !Theme.animEnabled) {
            pageLoader.slideX = 0; pageLoader.slideY = 0; pageLoader.opacity = 1;
            return;
        }
        const dist = Math.round(28 * Theme.fontScale);
        pageLoader.slideX = root._slideDir * dist;
        pageLoader.slideY = 0;
        pageLoader.opacity = 0;
        pageEnterAnim.restart();
    }

    function _componentFor(tabId) {
        const map = {
            wifi: netComp, sound: audioComp, bluetooth: btComp, notifications: notifComp,
            display: displayComp, theme: themeComp, apps: appsComp, dock: appsComp
        };
        return map[tabId] ?? homeComp;
    }

    function _syncTabHolds(open) {
        const netOn = open && root.activeTab === "wifi";
        if (netOn !== root._netHolding) {
            root._netHolding = netOn;
            NetworkService.setMenuOpen(netOn);
            if (netOn && NetworkService.wifiEnabled && !NetworkService.scanning) NetworkService.scan();
        }
        const btOn = open && root.activeTab === "bluetooth";
        if (btOn !== root._btHolding) { root._btHolding = btOn; BluetoothService.setMenuOpen(btOn); }
        const audioOn = open && (root.activeTab === "home" || root.activeTab === "sound");
        if (audioOn !== root._audioHolding) { root._audioHolding = audioOn; AudioService.setMenuOpen(audioOn); }
        const statsOn = open && root.activeTab === "home";
        if (statsOn !== root._statsHolding) {
            root._statsHolding = statsOn;
            if (statsOn) SystemStatsService.acquire("all"); else SystemStatsService.release("all");
        }
        const mediaOn = open && root.activeTab === "home";
        if (mediaOn !== root._mediaHolding) { root._mediaHolding = mediaOn; SpotifyService.setMenuOpen(mediaOn); }
        if (open && root.activeTab === "home") WeatherService.ensureFresh();
        if (open && root.activeTab === "theme") ThemePresets.reload();
        if (open && root.activeTab !== "home") root.focusPanel();
    }

    function _hold(on) {
        if (on === root._holding) return;
        root._holding = on;
        if (on) {
            root._slideDir = 0; root._morphReady = false;
            const requested = PopupService.startTab === "dock" ? "apps" : PopupService.startTab;
            root.activeTab = root.tabOrder.indexOf(requested) >= 0 ? requested : "home";
            SystemInfoService.refresh();
            root._syncTabHolds(true);
            Qt.callLater(() => { if (root && root.isOpen) root._morphReady = true; });
        } else {
            root._syncTabHolds(false);
            AppService.releaseCache();
        }
    }

    Component.onCompleted: if (root.isOpen) root._hold(true)
    onIsOpenChanged: root._hold(root.isOpen)
    onActiveTabChanged: root._syncTabHolds(root.isOpen)
    onTabRequested: backwards => root.cycleTab(backwards ? -1 : 1)
    onVisibleChanged: {
        if (!visible) root._morphReady = false;
        else if (root.isOpen && root.activeTab === "home" && pageLoader.item && pageLoader.item.focusSearch)
            Qt.callLater(() => { if (root && pageLoader.item && pageLoader.item.focusSearch) pageLoader.item.focusSearch(); });
    }
    Component.onDestruction: { root._syncTabHolds(false); root._hold(false); }

    ParallelAnimation {
        id: pageEnterAnim
        NumberAnimation { target: pageLoader; property: "slideX"; to: 0; duration: Theme.durNormal; easing.type: Theme.easing }
        NumberAnimation { target: pageLoader; property: "slideY"; to: 0; duration: Theme.durNormal; easing.type: Theme.easing }
        NumberAnimation { target: pageLoader; property: "opacity"; to: 1; duration: Theme.durNormal; easing.type: Theme.easing }
    }

    DrawerTabBar {
        model: root.navItems
        activeTab: root.activeTab
        trailingIcon: "power"
        trailingDanger: true
        onTabSelected: tabId => root.switchTab(tabId)
        onTrailingClicked: PopupService.open(PopupService.makeId("powerOverlay", root.screenName))
    }

    Item {
        id: pageViewport
        readonly property real targetH: pageLoader.item ? pageLoader.item.implicitHeight : 0
        Layout.fillWidth: true
        Layout.preferredHeight: implicitHeight
        implicitHeight: targetH
        clip: true

        Behavior on implicitHeight {
            enabled: root._morphReady && Theme.animEnabled
            NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing }
        }

        Loader {
            id: pageLoader
            property real slideX: 0
            property real slideY: 0
            width: pageViewport.width
            active: true
            sourceComponent: root._componentFor(root.activeTab)
            transform: Translate { x: pageLoader.slideX; y: pageLoader.slideY }
            onLoaded: {
                if (root.isOpen) {
                    root._playPageEnter();
                    if (root.activeTab !== "home")
                        Qt.callLater(() => { if (root && root.isOpen && root.activeTab !== "home") root.focusPanel(); });
                    if (!root._morphReady)
                        Qt.callLater(() => { if (root && root.isOpen) root._morphReady = true; });
                } else {
                    pageLoader.slideX = 0; pageLoader.slideY = 0; pageLoader.opacity = 1;
                }
            }
        }
    }

    Component {
        id: homeComp
        StartDashboardPage {
            active: root.isOpen || root.visible
            screenName: root.screenName
            onOpenTab: tabId => root.switchTab(tabId)
            onLaunchDone: root.close()
        }
    }
    Component { id: netComp;     StartNetworkPage { active: root.isOpen || root.visible } }
    Component { id: audioComp;   StartAudioPage {} }
    Component { id: btComp;      StartBluetoothPage { active: root.isOpen || root.visible } }
    Component { id: notifComp;   StartNotificationsPage {} }
    Component { id: displayComp; StartDisplayPage { currentScreenName: root.screenName } }
    Component { id: themeComp;   StartThemePage { active: root.isOpen || root.visible } }
    Component { id: appsComp;    StartAppsPage { active: root.isOpen || root.visible } }
}
