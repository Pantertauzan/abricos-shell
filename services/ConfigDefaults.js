.pragma library

// Single source of truth for persisted Abricos Shell setting defaults.

var values = {
    schemaVersion: 1,

    // ── Dimensions & drawer geometry ───────────────────────────
    uiScale: 1.0,
    barPosition: "top",
    barHeight: 34,
    barMargin: 0,
    islandSpacing: 6,
    sliderThickness: 20,
    barItemRadius: 10,
    islandRadius: 12,
    badgeRadius: 12,
    drawerRadius: 22,
    earRadius: 18,
    windowPadding: 14,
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
    themeWallpaper: "assets/wallpapers/blue.png",
    greeterMonitor: "",
    greeterAutoLogin: false,
    greeterDefaultUser: "",

    // ── Borders & window titlebars ─────────────────────────────
    islandOpacity: 1.0,
    windowOpacity: 1.0,
    borderOpacity: 0.25,
    borderWidth: 1,
    compositorBlur: false,
    syncWayfireTitlebars: true,

    // ── Animations ─────────────────────────────────────────────
    animationsEnabled: true,
    animationSpeed: 1.0,

    // ── Icons ──────────────────────────────────────────────────
    iconPack: "minimal",

    // ── Bar content & behavior ─────────────────────────────────
    layoutLeft: ["settings", "tray", "window"],
    layoutCenter: ["taskbar"],
    layoutRight: ["clock", "status"],
    monitorItems: ["cpu", "ram", "gpu"],
    statusItems: ["clipboard", "bluetooth", "network", "volume"],
    connectIslandItems: false,
    statsInterval: 2000,
    terminal: "",
    notificationsEnabled: true,
    notificationTimeout: 6000,
    notifPosition: "top-right",
    notifWidth: 380,
    notifRadius: 12,
    notifMaxVisible: 5,
    notifShowIcons: true,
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

    // ── Pinned top-taskbar apps ────────────────────────────────
    dockApps: [],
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
    cmdLogout: "sh -c 'if [ -n \"${XDG_SESSION_ID:-}\" ]; then loginctl terminate-session \"$XDG_SESSION_ID\"; else pkill -TERM -u \"$(id -u)\" -x wayfire; fi'",
    cmdReboot: "systemctl reboot",
    cmdShutdown: "systemctl poweroff",

    // ── Shell keybinds (synced to Wayfire & included in export) ─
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
        app1: "SUPER+1",
        app2: "SUPER+2",
        app3: "SUPER+3",
        app4: "SUPER+4",
        app5: "SUPER+5",
        app6: "SUPER+6",
        app7: "SUPER+7",
        app8: "SUPER+8",
        app9: "SUPER+9",
        appNew1: "SUPER+SHIFT+1",
        appNew2: "SUPER+SHIFT+2",
        appNew3: "SUPER+SHIFT+3",
        appNew4: "SUPER+SHIFT+4",
        appNew5: "SUPER+SHIFT+5",
        appNew6: "SUPER+SHIFT+6",
        appNew7: "SUPER+SHIFT+7",
        appNew8: "SUPER+SHIFT+8",
        appNew9: "SUPER+SHIFT+9"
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

function defaultStatusItems() {
    return values.statusItems.slice();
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
}

function resolveConfigPath(envConfig, xdgConfigHome, home, fallbackShellConfig) {
    var explicit = String(envConfig ?? "").trim();
    if (explicit !== "")
        return explicit;
    var xdg = String(xdgConfigHome ?? "").trim().replace(/\/+$/, "");
    if (xdg !== "")
        return xdg + "/abricos/wayfire/config.json";
    var h = String(home ?? "").trim().replace(/\/+$/, "");
    if (h !== "")
        return h + "/.config/abricos/wayfire/config.json";
    return String(fallbackShellConfig ?? "");
}

function portablePath(rawPath, home) {
    var s = String(rawPath ?? "").trim();
    var h = String(home ?? "").trim().replace(/\/+$/, "");
    if (h !== "" && s.indexOf(h + "/") === 0)
        return "~/" + s.slice(h.length + 1);
    return s;
}
