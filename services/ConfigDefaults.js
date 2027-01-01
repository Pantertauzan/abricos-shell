.pragma library

// Single source of truth for persisted Quicky Shell setting defaults.

var values = {
    schemaVersion: 1,

    // ── Dimensions & drawer geometry ───────────────────────────
    uiScale: 1.0,
    barPosition: "top",
    barStyle: "full",
    drawerStyle: "connected",
    joinedBoxesSquare: true,
    barHeight: 34,
    barMargin: 0,
    islandSpacing: 6,
    sliderThickness: 20,
    barItemRadius: 5,
    islandRadius: 16,
    badgeRadius: 14,
    drawerRadius: 24,
    earRadius: 18,
    windowPadding: 14,
    tagRoundness: 100,
    fontScale: 1.0,
    fontFamily: "Noto Sans",

    // ── Theme & colors (default: Nord Frost) ───────────────────
    themePreset: "Nord Frost",
    colorIslandBg: "#1E2B52",
    colorCardBg: "#28396B",
    colorBadgeFill: "#6E8EF2",
    colorForeground: "#131B36",
    colorAccent: "#A9C0FF",
    colorBorder: "#4C64A8",
    colorText: "#F2F5FF",
    colorUrgent: "#F0646B",
    colorCapsule: "#152040",
    customThemes: [],
    syncMangoBorders: true,
    syncMangoTitlebars: true,
    themeWallpaper: "assets/wallpapers/blue.png",
    greeterMonitor: "",
    greeterAutoLogin: false,
    greeterDefaultUser: "",

    // ── Borders ────────────────────────────────────────────────
    islandOpacity: 1.0,
    windowOpacity: 1.0,
    borderOpacity: 0.25,
    borderWidth: 1,
    compositorBlur: false,

    // ── Animations ─────────────────────────────────────────────
    animationsEnabled: true,
    animationSpeed: 1.0,

    // ── Icons ──────────────────────────────────────────────────
    iconPack: "minimal",

    // ── Bar content & behavior ─────────────────────────────────
    layoutLeft: ["settings", "tags", "tray"],
    layoutCenter: ["window"],
    layoutRight: ["clock", "status"],
    monitorItems: ["cpu", "ram", "gpu"],
    statusItems: ["clipboard", "bluetooth", "network", "volume", "battery"],
    connectIslandItems: false,
    superTabWorkspaceScroll: true,
    statsInterval: 2000,
    terminal: "",
    notificationsEnabled: true,
    notificationTimeout: 6000,
    notifPosition: "top-right",
    notifWidth: 380,
    notifRadius: 16,
    notifMaxVisible: 5,
    notifShowIcons: true,
    tagCount: 8,
    clockFormat: "HH:mm dd/MM/yyyy",
    dateLanguage: "en",
    windowTitleMaxWidth: 360,
    spotifyHideWhenClosed: true,
    weatherAutoLocation: false,
    weatherLocation: "",
    weatherUnit: "C",

    // ── Desktop widgets ────────────────────────────────────────
    desktopWidgetsEnabled: true,
    desktopWidgetsLocked: false,
    desktopWidgets: [
        { id: "clock-1", type: "clock", screen: "", x: 0.5, y: 0.14, scale: 1.0, enabled: true }
    ],

    // ── Bottom app dock ────────────────────────────────────────
    dockMode: "start",
    dockApps: [],
    dockIconSize: 48,
    keyboardLayouts: [
        { label: "ENG", xkb: "English (US)" },
        { label: "RO", xkb: "Romanian" },
        { label: "RU", xkb: "Russian" }
    ],

    // ── Backends ───────────────────────────────────────────────
    liveAudio: true,
    audioBackend: "auto",
    liveNetwork: true,
    liveLayout: true,
    livePower: true,
    cmdLock: "loginctl lock-session",
    cmdSuspend: "systemctl suspend",
    cmdLogout: "mmsg dispatch quit",
    cmdReboot: "systemctl reboot",
    cmdShutdown: "systemctl poweroff",

    // ── Shell keybinds (synced to MangoWM & included in export) ─
    keybinds: {
        start: "SUPER+Super_L",
        launcher: "SUPER+d",
        quickSettings: "SUPER+a",
        audioControl: "SUPER+CTRL+v",
        settings: "SUPER+Escape",
        clipboard: "SUPER+v",
        notifications: "SUPER+h",
        power: "SUPER+p",
        screenshot: "SUPER+SHIFT+s",
        nextWorkspace: "SUPER+Tab",
        prevWorkspace: "SUPER+SHIFT+Tab",
        dock1: "CTRL+SHIFT+1",
        dock2: "CTRL+SHIFT+2",
        dock3: "CTRL+SHIFT+3",
        dock4: "CTRL+SHIFT+4",
        dock5: "CTRL+SHIFT+5",
        dock6: "CTRL+SHIFT+6",
        dock7: "CTRL+SHIFT+7",
        dock8: "CTRL+SHIFT+8",
        dock9: "CTRL+SHIFT+9"
    }
};

var colorKeys = [
    "colorIslandBg", "colorCardBg", "colorBadgeFill", "colorForeground", "colorAccent",
    "colorBorder", "colorText", "colorUrgent", "colorCapsule"
];

function clone(v) {
    return JSON.parse(JSON.stringify(v));
}

function toPlain(v) {
    if (v === null || v === undefined || typeof v !== "object")
        return v;
    if (Array.isArray(v) || typeof v.length === "number") {
        var arr = [];
        for (var i = 0; i < v.length; i++)
            arr.push(toPlain(v[i]));
        return arr;
    }
    var obj = {};
    var keys = Object.keys(v).sort();
    for (var j = 0; j < keys.length; j++)
        obj[keys[j]] = toPlain(v[keys[j]]);
    return obj;
}

function snapshot(adapter) {
    var o = {};
    var keys = Object.keys(values);
    for (var i = 0; i < keys.length; i++)
        o[keys[i]] = toPlain(adapter[keys[i]]);
    return JSON.stringify(o);
}

function defaultStatusItems(hasBrightness, hasBattery) {
    var out = values.statusItems.slice();
    if (hasBrightness && out.indexOf("brightness") < 0)
        out.splice(Math.max(0, out.indexOf("network")), 0, "brightness");
    if (!hasBattery)
        out = out.filter(function(id) { return id !== "battery"; });
    else if (out.indexOf("battery") < 0)
        out.push("battery");
    return out;
}

function hasIsland(adapter, id) {
    return [adapter.layoutLeft, adapter.layoutCenter, adapter.layoutRight]
        .some(function(arr) { return toPlain(arr || []).indexOf(id) >= 0; });
}

function migrate(adapter) {
    var ver = Number(adapter.schemaVersion) || 0;
    if (ver < 1) {
        var curW = toPlain(adapter.desktopWidgets || []);
        if (!Array.isArray(curW) || curW.length === 0)
            adapter.desktopWidgets = clone(values.desktopWidgets);
        var curCustom = toPlain(adapter.customThemes || []);
        adapter.customThemes = Array.isArray(curCustom) ? curCustom : [];
        adapter.schemaVersion = values.schemaVersion;
    }
    if (adapter.themeWallpaper === "assets/wallpapers/pink.png")
        adapter.themeWallpaper = "assets/wallpapers/cupcake.png";
    if (adapter.themePreset === "Cross My Heart" || adapter.themeWallpaper === "assets/wallpapers/cmh.png") {
        adapter.themePreset = "Nord Frost";
        adapter.themeWallpaper = "assets/wallpapers/blue.png";
    }
}

function resolveConfigPath(envConfig, xdgConfigHome, home, fallbackShellConfig) {
    var explicit = String(envConfig ?? "").trim();
    if (explicit !== "")
        return explicit;
    var xdg = String(xdgConfigHome ?? "").trim().replace(/\/+$/, "");
    if (xdg !== "")
        return xdg + "/quicky/mango_stacking/config.json";
    var h = String(home ?? "").trim().replace(/\/+$/, "");
    if (h !== "")
        return h + "/.config/quicky/mango_stacking/config.json";
    return String(fallbackShellConfig ?? "");
}

function portablePath(rawPath, home) {
    var s = String(rawPath ?? "").trim();
    var h = String(home ?? "").trim().replace(/\/+$/, "");
    if (h !== "" && s.indexOf(h + "/") === 0)
        return "~/" + s.slice(h.length + 1);
    return s;
}
