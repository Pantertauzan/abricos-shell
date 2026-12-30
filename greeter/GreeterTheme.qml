pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Loads the synced Abricos theme palette & wallpaper from /var/lib/abricos-greeter/theme.json
// (or falls back to the local ../config.json in preview mode, and safe Mockup Green defaults).
// Never fails on missing/corrupt files so the login screen always renders cleanly.
Singleton {
    id: root

    readonly property string stateDir: Quickshell.env("ABRICOS_GREETER_STATE") || "/var/lib/abricos-greeter"
    readonly property string sharedConfigPath: stateDir + "/theme.json"
    readonly property string _xdgConfigBase: {
        const xdg = String(Quickshell.env("XDG_CONFIG_HOME") || "").trim().replace(/\/+$/, "");
        if (xdg !== "") return xdg;
        const home = String(Quickshell.env("HOME") || "").trim().replace(/\/+$/, "");
        if (home !== "") return home + "/.config";
        return "";
    }
    readonly property var _previewConfigCandidates: {
        const list = [];
        const pushUnique = p => {
            const s = String(p || "").trim();
            if (s !== "" && list.indexOf(s) < 0)
                list.push(s);
        };

        pushUnique(Quickshell.env("ABRICOS_CONFIG"));

        const xdg = root._xdgConfigBase;
        const envVariant = String(Quickshell.env("ABRICOS_VARIANT") || "").trim().toLowerCase();
        if (xdg !== "" && /^[a-z0-9_-]+$/.test(envVariant))
            pushUnique(xdg + "/abricos/" + envVariant + "/config.json");

        // Normalize . and .. segments so unnormalized shellPath("..") still yields the shell dir name.
        const rawShell = String(Quickshell.shellPath("..") || "").replace(/^file:\/\//, "");
        const normParts = [];
        for (const seg of rawShell.split("/")) {
            if (seg === "" || seg === ".") continue;
            if (seg === "..") normParts.pop();
            else normParts.push(seg);
        }
        const dirName = normParts.length > 0 ? normParts[normParts.length - 1].toLowerCase() : "";
        const dirVariant = (dirName === "abricos-mango_stacking" || dirName === "abricos-mango-stacking") ? "mango_stacking"
            : (dirName === "abricos-wayfire" ? "wayfire"
            : (dirName === "abricos-mango" ? "mango" : ""));
        if (xdg !== "" && dirVariant !== "")
            pushUnique(xdg + "/abricos/" + dirVariant + "/config.json");

        if (xdg !== "") {
            pushUnique(xdg + "/abricos/mango_stacking/config.json");
            pushUnique(xdg + "/abricos/wayfire/config.json");
            pushUnique(xdg + "/abricos/mango/config.json");
            pushUnique(xdg + "/abricos/config.json");
        }
        pushUnique(Quickshell.shellPath("../config.json"));
        return list;
    }
    readonly property string previewConfigPath: (root._previewIndex >= 0 && root._previewIndex < root._previewConfigCandidates.length)
        ? root._previewConfigCandidates[root._previewIndex]
        : (root._previewConfigCandidates.length > 0 ? root._previewConfigCandidates[0] : "")

    // Raw parsed theme values (safe defaults = Nord Frost)
    property string themePreset: "Nord Frost"
    property color colorIslandBg: "#1E2B52"
    property color colorCardBg: "#28396B"
    property color colorBadgeFill: "#6E8EF2"
    property color colorAccent: "#A9C0FF"
    property color colorBorder: "#4C64A8"
    property color colorText: "#F2F5FF"
    property color colorUrgent: "#F0646B"
    property string fontFamily: "Noto Sans"
    property real fontScale: 1.0
    property int islandRadius: 12
    property int badgeRadius: 12
    property int borderWidth: 1
    property real borderOpacity: 0.25
    property real windowOpacity: 1.0
    property string iconPack: "minimal"
    property bool animEnabled: true
    property string dateLanguage: "en"
    property string defaultUser: ""
    property string defaultSession: ""
    property string loginMonitor: ""
    property string wallpaperPath: ""
    property string avatarPath: ""

    // Derived UI tokens synced to Abricos's desktop Theme.qml
    readonly property color panelBg: Qt.alpha(colorIslandBg, Math.max(0.55, Math.min(0.95, windowOpacity)))
    readonly property color cardBg: Qt.alpha(colorCardBg, Math.max(0.72, Math.min(0.96, windowOpacity + 0.1)))
    readonly property color pillBg: Qt.alpha(colorIslandBg, 0.78)
    readonly property color pillHoverBg: Qt.alpha(colorCardBg, 0.88)
    readonly property color popoverBg: Qt.alpha(colorIslandBg, 0.88)
    readonly property color fieldBg: Qt.lighter(colorCardBg, 1.15)
    readonly property color fieldFocusBg: Qt.lighter(colorCardBg, 1.24)
    readonly property color fadeBg: Qt.darker(colorIslandBg, 6.0)
    readonly property color badgeFill: colorBadgeFill
    readonly property color badgeFg: contrastOn(colorBadgeFill)
    readonly property color accent: colorAccent
    readonly property color text: colorText
    readonly property color textDim: Qt.alpha(colorText, 0.76)
    readonly property color textFaint: Qt.alpha(colorText, 0.48)
    readonly property color border: Qt.alpha(colorBorder, 0.55)
    readonly property color urgent: colorUrgent
    readonly property color urgentFg: contrastOn(colorUrgent)

    readonly property int cardRadius: Math.max(0, islandRadius)
    readonly property int fieldRadius: Math.max(0, badgeRadius)
    readonly property int thinBorder: Math.max(1, Math.min(2, borderWidth))
    readonly property int fontSize: Math.round(14 * fontScale)
    readonly property int fontSizeSmall: Math.round(12 * fontScale)
    readonly property int fontSizeLarge: Math.round(18 * fontScale)
    readonly property int clockSize: Math.round(78 * fontScale)

    readonly property string avatarUrl: {
        const a = String(avatarPath || "").trim();
        if (a !== "") {
            if (a.startsWith("file://")) return a;
            if (a.startsWith("/")) return root._fileUrl(a);
            return root._fileUrl(Quickshell.shellPath(a));
        }
        return root._fileUrl(Quickshell.shellPath("assets/mascot-cupcake.png"));
    }

    readonly property string wallsBase: Quickshell.env("ABRICOS_GREETER_WALLS") || Quickshell.shellPath("assets/wallpapers")

    function _fileUrl(path) {
        return "file://" + encodeURI(String(path)).replace(/#/g, "%23").replace(/\?/g, "%3F");
    }

    function formatLongDate(dt) {
        if (!(dt instanceof Date) || isNaN(dt.getTime())) return "";
        const ro = root.dateLanguage === "ro";
        const days = ro
            ? ["Duminică", "Luni", "Marți", "Miercuri", "Joi", "Vineri", "Sâmbătă"]
            : ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
        const months = ro
            ? ["Ianuarie", "Februarie", "Martie", "Aprilie", "Mai", "Iunie", "Iulie", "August", "Septembrie", "Octombrie", "Noiembrie", "Decembrie"]
            : ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
        return days[dt.getDay()] + ", " + dt.getDate() + " " + months[dt.getMonth()] + " " + dt.getFullYear();
    }

    readonly property string wallpaperUrl: {
        const w = String(wallpaperPath || "").trim();
        if (w !== "") {
            if (w.startsWith("file://")) return w;
            if (w.startsWith("/")) return root._fileUrl(w);
            return root._fileUrl(Quickshell.shellPath(w));
        }
        const byPreset = {
            "Mockup Green": "green.png",
            "Nord Frost": "blue.png",
            "Stardust": "sdc.png",
            "Cupcake": "cupcake.png",
            "Black": "black.png",
            "White": "white.png",
            "SOAD": "soad.png",
            "Cross My Heart": "cmh.png",
            "Californication": "californication.png"
        };
        const file = byPreset[themePreset] || "blue.png";
        return root._fileUrl(wallsBase + "/" + file);
    }

    function contrastOn(c) {
        const col = Qt.color(c);
        const lum = 0.2126 * col.r + 0.7152 * col.g + 0.0722 * col.b;
        return lum > 0.52 ? Qt.color("#14181E") : Qt.color("#F4F7FA");
    }

    readonly property string iconsBase: Quickshell.env("ABRICOS_GREETER_ICONS") || Quickshell.shellPath("assets/icons")

    function iconUrl(name) {
        const pack = (iconPack === "default" || iconPack === "minimal") ? iconPack : "minimal";
        return root._fileUrl(iconsBase + "/" + pack + "/" + name + ".svg");
    }

    function _applyObj(obj, baseDir) {
        if (!obj || typeof obj !== "object")
            return;
        const hexRe = /^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/;
        const colorKeys = [
            "colorIslandBg", "colorCardBg", "colorBadgeFill",
            "colorAccent", "colorBorder", "colorText", "colorUrgent"
        ];
        for (const k of colorKeys) {
            const v = String(obj[k] ?? "").trim();
            if (hexRe.test(v))
                root[k] = v;
        }
        if (typeof obj.themePreset === "string" && obj.themePreset !== "")
            root.themePreset = obj.themePreset;
        if (typeof obj.fontFamily === "string" && obj.fontFamily.trim() !== "")
            root.fontFamily = obj.fontFamily.trim();
        if (typeof obj.fontScale === "number" && obj.fontScale >= 0.7 && obj.fontScale <= 1.5)
            root.fontScale = obj.fontScale;
        if (typeof obj.islandRadius === "number")
            root.islandRadius = Math.max(0, Math.min(40, Math.round(obj.islandRadius)));
        if (typeof obj.badgeRadius === "number")
            root.badgeRadius = Math.max(0, Math.min(24, Math.round(obj.badgeRadius)));
        if (typeof obj.borderWidth === "number")
            root.borderWidth = Math.max(0, Math.min(4, Math.round(obj.borderWidth)));
        if (typeof obj.borderOpacity === "number")
            root.borderOpacity = Math.max(0, Math.min(1, obj.borderOpacity));
        if (typeof obj.windowOpacity === "number")
            root.windowOpacity = 0.6 + 0.4 * Math.max(0, Math.min(1, obj.windowOpacity));
        if (typeof obj.iconPack === "string" && obj.iconPack !== "")
            root.iconPack = obj.iconPack;
        if (typeof obj.animationsEnabled === "boolean")
            root.animEnabled = obj.animationsEnabled;
        if (typeof obj.dateLanguage === "string")
            root.dateLanguage = obj.dateLanguage.toLowerCase() === "ro" ? "ro" : "en";
        const du = String(obj.defaultUser ?? obj.greeterDefaultUser ?? "").trim();
        if (du !== "")
            root.defaultUser = du;
        if (typeof obj.defaultSession === "string" && obj.defaultSession.trim() !== "")
            root.defaultSession = obj.defaultSession.trim();
        const lm = String(obj.loginMonitor ?? obj.greeterMonitor ?? "").trim();
        root.loginMonitor = lm;

        let ap = String(obj.avatarPath ?? "").trim();
        if (ap !== "") {
            if (ap.startsWith("~/")) {
                const home = Quickshell.env("HOME") || "";
                root.avatarPath = home !== "" ? (home + ap.slice(1)) : ap;
            } else if (ap.startsWith("/")) {
                root.avatarPath = ap;
            } else if (baseDir !== "") {
                root.avatarPath = baseDir + "/" + ap;
            } else {
                root.avatarPath = ap;
            }
        }

        let wp = String(obj.wallpaperPath ?? obj.themeWallpaper ?? "").trim();
        if (wp !== "") {
            wp = wp.replace(/(^|\/)pink\.png$/, "$1cupcake.png");
            if (wp.startsWith("~/")) {
                const home = Quickshell.env("HOME") || "";
                root.wallpaperPath = home !== "" ? (home + wp.slice(1)) : wp;
            } else if (wp.startsWith("/")) {
                root.wallpaperPath = wp;
            } else if (baseDir !== "") {
                root.wallpaperPath = baseDir + "/" + wp;
            } else {
                root.wallpaperPath = wp;
            }
        }
    }

    function _parse(text, baseDir) {
        try {
            root._applyObj(JSON.parse(text), baseDir);
        } catch (e) {
            console.warn("[GreeterTheme] invalid JSON, using defaults:", e);
        }
    }

    property bool _usePreview: false
    property int _previewIndex: 0
    property bool _previewExhausted: false

    FileView {
        id: sharedFile
        path: root.sharedConfigPath
        blockLoading: true
        printErrors: false
        onLoaded: root._parse(sharedFile.text(), root.stateDir)
        onLoadFailed: root._usePreview = true
    }

    // Fallback for local preview (`abricos greeter-preview`) when /var/lib/abricos-greeter isn't set up.
    FileView {
        id: previewFile
        path: (root._usePreview && !root._previewExhausted) ? root.previewConfigPath : ""
        printErrors: false
        onLoaded: root._parse(previewFile.text(), Quickshell.shellPath(".."))
        onLoadFailed: {
            if (!root._usePreview || root._previewExhausted)
                return;
            if (root._previewIndex + 1 < root._previewConfigCandidates.length)
                root._previewIndex += 1;
            else
                root._previewExhausted = true;
        }
    }
}
