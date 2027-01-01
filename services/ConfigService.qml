pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "config"
import "ConfigDefaults.js" as Defaults

// Single-file user settings in ~/.config/abricos/config.json (FileView + JsonAdapter).
Singleton {
    id: root

    readonly property alias options: adapter
    readonly property var colorKeys: Defaults.colorKeys
    readonly property string configPath: Defaults.resolveConfigPath(
        Quickshell.env("ABRICOS_CONFIG"), Quickshell.env("XDG_CONFIG_HOME"),
        Quickshell.env("HOME"), Quickshell.shellPath("config.json"))
    readonly property bool shareBusy: share.busy
    readonly property string shareStatus: share.statusText
    property string _lastSaved: ""
    property real _lastWriteAt: 0
    property bool _triedLegacyInit: false

    signal configLoaded()

    function snapshot() { return Defaults.snapshot(adapter); }
    function set(key, value) {
        if (!(key in Defaults.values)) { console.warn("[ConfigService] unknown setting:", key); return; }
        adapter[key] = key === "themeWallpaper" ? Defaults.portablePath(value, Quickshell.env("HOME")) : value;
        saveTimer.restart();
    }
    function setColor(key, hex) {
        const h = String(hex).trim();
        if (colorKeys.indexOf(key) < 0 || !/^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(h)) return false;
        adapter[key] = h.toUpperCase(); adapter.themePreset = "Custom"; saveTimer.restart(); return true;
    }
    function applyPreset(name) {
        const p = ThemePresets.get(name);
        if (!p) return;
        for (const key of colorKeys) if (p[key] !== undefined) adapter[key] = p[key];
        adapter.themePreset = name; saveTimer.restart();
    }
    function hasIsland(id) { return Defaults.hasIsland(adapter, id); }
    readonly property bool hasStatusIsland: hasIsland("status")
    function statusBadgeShown(id) { return root.hasStatusIsland && Defaults.toPlain(adapter.statusItems ?? []).indexOf(id) >= 0; }
    function resetDefaults() {
        for (const key of Object.keys(Defaults.values)) adapter[key] = Defaults.clone(Defaults.values[key]);
        adapter.statusItems = Defaults.defaultStatusItems(BrightnessService.available || BatteryService.available, BatteryService.available);
        saveTimer.restart();
    }
    function exportConfig(outPath, includePrivate) { root.saveNow(); share.exportShareable(outPath || "", !!includePrivate); }
    function importConfig(inPath, overwritePrivate) { share.importFromFile(inPath || "", !!overwritePrivate); }
    function copyConfigPath() { share.copyPathToClipboard(); }
    function _writeFreshDefaults() {
        adapter.schemaVersion = Defaults.values.schemaVersion;
        root._lastSaved = root.snapshot(); root._lastWriteAt = Date.now();
        file.writeAdapter();
    }

    ConfigShare {
        id: share
        configPath: root.configPath
        onMigrationDone: migrated => { if (migrated) file.reload(); else { root._writeFreshDefaults(); root.configLoaded(); } }
        onImportDone: ok => { if (ok) file.reload(); }
    }

    FileView {
        id: file
        path: root.configPath; watchChanges: true; blockLoading: true; printErrors: false
        onLoaded: {
            root._lastSaved = root.snapshot(); Defaults.migrate(adapter);
            if (root.snapshot() !== root._lastSaved) saveTimer.restart();
            root.configLoaded();
        }
        onFileChanged: { if (!saveTimer.running && Date.now() - root._lastWriteAt > 600) reload(); }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound && !root._triedLegacyInit) { root._triedLegacyInit = true; share.runLegacyInit(); return; }
            if (error === FileViewError.FileNotFound) root._writeFreshDefaults();
            else console.warn("[ConfigService] failed to load", root.configPath, "(error", error, ")");
            root.configLoaded();
        }
        onAdapterUpdated: saveTimer.restart()

        JsonAdapter {
            id: adapter
            property int schemaVersion: 0
            property real uiScale: Defaults.values.uiScale
            property string barPosition: Defaults.values.barPosition
            property string barStyle: Defaults.values.barStyle
            property string drawerStyle: Defaults.values.drawerStyle
            property bool joinedBoxesSquare: Defaults.values.joinedBoxesSquare
            property int barHeight: Defaults.values.barHeight
            property int barMargin: Defaults.values.barMargin
            property int islandSpacing: Defaults.values.islandSpacing
            property int sliderThickness: Defaults.values.sliderThickness
            property int barItemRadius: Defaults.values.barItemRadius
            property int islandRadius: Defaults.values.islandRadius
            property int badgeRadius: Defaults.values.badgeRadius
            property int drawerRadius: Defaults.values.drawerRadius
            property int earRadius: Defaults.values.earRadius
            property int windowPadding: Defaults.values.windowPadding
            property int tagRoundness: Defaults.values.tagRoundness
            property real fontScale: Defaults.values.fontScale
            property string fontFamily: Defaults.values.fontFamily
            property string themePreset: Defaults.values.themePreset
            property string colorIslandBg: Defaults.values.colorIslandBg
            property string colorCardBg: Defaults.values.colorCardBg
            property string colorBadgeFill: Defaults.values.colorBadgeFill
            property string colorForeground: Defaults.values.colorForeground
            property string colorAccent: Defaults.values.colorAccent
            property string colorBorder: Defaults.values.colorBorder
            property string colorText: Defaults.values.colorText
            property string colorUrgent: Defaults.values.colorUrgent
            property string colorCapsule: Defaults.values.colorCapsule
            property var customThemes: Defaults.clone(Defaults.values.customThemes)
            property bool syncMangoBorders: Defaults.values.syncMangoBorders
            property bool syncMangoTitlebars: Defaults.values.syncMangoTitlebars
            property string themeWallpaper: Defaults.values.themeWallpaper
            property string greeterMonitor: Defaults.values.greeterMonitor
            property bool greeterAutoLogin: Defaults.values.greeterAutoLogin
            property string greeterDefaultUser: Defaults.values.greeterDefaultUser
            property real islandOpacity: Defaults.values.islandOpacity
            property real windowOpacity: Defaults.values.windowOpacity
            property real borderOpacity: Defaults.values.borderOpacity
            property int borderWidth: Defaults.values.borderWidth
            property bool compositorBlur: Defaults.values.compositorBlur
            property bool animationsEnabled: Defaults.values.animationsEnabled
            property real animationSpeed: Defaults.values.animationSpeed
            property string iconPack: Defaults.values.iconPack
            property var layoutLeft: Defaults.clone(Defaults.values.layoutLeft)
            property var layoutCenter: Defaults.clone(Defaults.values.layoutCenter)
            property var layoutRight: Defaults.clone(Defaults.values.layoutRight)
            property var monitorItems: Defaults.clone(Defaults.values.monitorItems)
            property var statusItems: Defaults.clone(Defaults.values.statusItems)
            property bool connectIslandItems: Defaults.values.connectIslandItems
            property bool superTabWorkspaceScroll: Defaults.values.superTabWorkspaceScroll
            property int statsInterval: Defaults.values.statsInterval
            property string terminal: Defaults.values.terminal
            property bool notificationsEnabled: Defaults.values.notificationsEnabled
            property int notificationTimeout: Defaults.values.notificationTimeout
            property string notifPosition: Defaults.values.notifPosition
            property int notifWidth: Defaults.values.notifWidth
            property int notifRadius: Defaults.values.notifRadius
            property int notifMaxVisible: Defaults.values.notifMaxVisible
            property bool notifShowIcons: Defaults.values.notifShowIcons
            property int tagCount: Defaults.values.tagCount
            property string clockFormat: Defaults.values.clockFormat
            property string dateLanguage: Defaults.values.dateLanguage
            property int windowTitleMaxWidth: Defaults.values.windowTitleMaxWidth
            property bool spotifyHideWhenClosed: Defaults.values.spotifyHideWhenClosed
            property bool weatherAutoLocation: Defaults.values.weatherAutoLocation
            property string weatherLocation: Defaults.values.weatherLocation
            property string weatherUnit: Defaults.values.weatherUnit
            property bool desktopWidgetsEnabled: Defaults.values.desktopWidgetsEnabled
            property bool desktopWidgetsLocked: Defaults.values.desktopWidgetsLocked
            property var desktopWidgets: Defaults.clone(Defaults.values.desktopWidgets)
            property string dockMode: Defaults.values.dockMode
            property var dockApps: Defaults.clone(Defaults.values.dockApps)
            property int dockIconSize: Defaults.values.dockIconSize
            property var keyboardLayouts: Defaults.clone(Defaults.values.keyboardLayouts)
            property bool liveAudio: Defaults.values.liveAudio
            property string audioBackend: Defaults.values.audioBackend
            property bool liveNetwork: Defaults.values.liveNetwork
            property bool liveLayout: Defaults.values.liveLayout
            property bool livePower: Defaults.values.livePower
            property string cmdLock: Defaults.values.cmdLock
            property string cmdSuspend: Defaults.values.cmdSuspend
            property string cmdLogout: Defaults.values.cmdLogout
            property string cmdReboot: Defaults.values.cmdReboot
            property string cmdShutdown: Defaults.values.cmdShutdown
            property var keybinds: Defaults.clone(Defaults.values.keybinds)
        }
    }

    function saveNow() {
        saveTimer.stop();
        const s = root.snapshot();
        if (s === root._lastSaved) return;
        root._lastSaved = s;
        root._lastWriteAt = Date.now();
        file.writeAdapter();
    }

    Timer { id: saveTimer; interval: 400; onTriggered: root.saveNow() }
}
