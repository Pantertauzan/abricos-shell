pragma Singleton

import QtQuick
import Quickshell
import "ConfigDefaults.js" as Defaults

// Derived, read-only design tokens for Abricos Shell.
// Visual code reads ONLY from here (never raw hex values).
Singleton {
    id: root

    readonly property var o: ConfigService.options

    readonly property real scale: {
        const s = Number(o.uiScale);
        return Math.max(0.5, Math.min(2.0, isFinite(s) && s > 0 ? s : 1.0));
    }

    // ── Bar & attached drawer geometry ──────────────────────────
    readonly property int barHeight: Math.round(Math.max(28, Math.min(44, o.barHeight)) * scale)
    readonly property int edgeMargin: 0
    readonly property int barOuterHeight: barHeight
    readonly property int islandSpacing: Math.round(Math.max(0, o.islandSpacing) * scale)
    readonly property int sliderThickness: Math.max(6, Math.min(24, o.sliderThickness))
    readonly property int islandPadding: Math.max(2, Math.round(barHeight * 0.12))
    readonly property int badgeHeight: barHeight - 2 * islandPadding
    readonly property int badgeRadiusMax: 15
    readonly property int _badgeRadiusMaxPx: Math.max(1, Math.round(badgeRadiusMax * scale))
    readonly property int barItemRadius: Math.max(0, Math.min(Math.round(o.barItemRadius * scale), _badgeRadiusMaxPx, Math.floor(badgeHeight / 2)))
    readonly property int badgeRadius: Math.max(0, Math.min(Math.round(o.badgeRadius * scale), _badgeRadiusMaxPx))
    readonly property int islandRadius: Math.max(0, Math.min(Math.round(o.islandRadius * scale), 30))
    readonly property int drawerRadius: Math.round(Math.max(8, Math.min(34, o.drawerRadius)) * scale)
    readonly property int earRadius: Math.round(Math.max(0, Math.min(28, o.earRadius)) * scale)
    readonly property real tagRoundness: Math.max(0, Math.min(100, o.tagRoundness)) / 100
    readonly property int badgeSpacing: Math.max(3, Math.round(barHeight * 0.14))
    readonly property int badgePadding: Math.max(4, Math.round(badgeHeight * 0.32))
    readonly property int iconSize: Math.round(badgeHeight * 0.68)
    readonly property int borderWidth: o.borderWidth > 0 ? Math.max(1, Math.round(o.borderWidth * scale)) : 0
    readonly property int thinBorderWidth: Math.min(1, borderWidth)

    // ── Typography ──────────────────────────────────────────────
    readonly property string requestedFont: o.fontFamily
    readonly property bool _isDefaultFont: requestedFont === "" || requestedFont === Defaults.values.fontFamily
    readonly property bool _fontListed: !_isDefaultFont && FontService.usable(requestedFont)
    readonly property real _fontLine: _isDefaultFont ? 0 : fontProbe.height
    readonly property real _fontCap: {
        if (_isDefaultFont) return 0;
        void fontProbe.font;
        return fontProbe.tightBoundingRect("H").height;
    }
    readonly property real _fontWidth: {
        if (_isDefaultFont) return 0;
        void fontProbe.font;
        return fontProbe.advanceWidth("Hamburgefonstiv") / 15;
    }
    readonly property bool fontUsable: _isDefaultFont
        || (_fontListed
            && _fontLine >= 90 && _fontLine <= 165
            && _fontCap >= 50 && _fontCap <= 85
            && _fontWidth >= 28 && _fontWidth <= 80)
    readonly property string fontFamily: fontUsable && !_isDefaultFont ? requestedFont : Defaults.values.fontFamily

    FontMetrics {
        id: fontProbe
        font.family: root._fontListed ? root.requestedFont : Defaults.values.fontFamily
        font.pixelSize: root._isDefaultFont ? 12 : 100
    }

    readonly property real _rawFontScale: Math.max(0.5, Number(o.fontScale) || 1.0)
    readonly property real fontScale: _rawFontScale * scale
    readonly property int fontWeight: Font.Medium
    readonly property int fontSize: Math.max(9, Math.round(badgeHeight * 0.52 * _rawFontScale))
    readonly property int menuFontSize: Math.round(13 * fontScale)
    readonly property int menuFontSizeSmall: Math.round(11 * fontScale)
    readonly property int menuFontSizeLarge: Math.round(16 * fontScale)
    readonly property int menuFontSizeHuge: Math.round(30 * fontScale)

    // ── Menu geometry ───────────────────────────────────────────
    readonly property int windowPadding: Math.max(6, Math.min(28, o.windowPadding))
    readonly property int menuPadding: Math.round(windowPadding * fontScale)
    readonly property int menuSpacing: Math.round(Math.max(4, windowPadding * (10 / 14)) * fontScale)
    readonly property int menuRadius: Math.round(Math.max(6, Math.min(26, o.islandRadius + 2)) * scale)
    readonly property int menuRowHeight: Math.round(34 * fontScale)
    readonly property int menuIconSize: Math.round(18 * fontScale)
    readonly property int menuWidth: Math.round(320 * fontScale)
    readonly property int menuGap: Math.max(4, Math.round(6 * scale))

    // ── Notifications ───────────────────────────────────────────
    readonly property int notifWidth: Math.round(Math.max(240, Math.min(640, o.notifWidth)) * fontScale)
    readonly property int notifRadius: Math.round(Math.max(0, Math.min(30, o.notifRadius)) * scale)
    readonly property int notifMinHeight: Math.round(72 * fontScale)

    // ── Colors & opacity ────────────────────────────────────────
    readonly property bool frosted: o.compositorBlur
    readonly property real _rawIslandOp: Math.max(0.35, Math.min(1, Number(o.islandOpacity) || 0.92))
    readonly property real _rawWindowOp: Math.max(0.55, Math.min(1, isNaN(Number(o.windowOpacity)) ? 0.92 : Number(o.windowOpacity)))
    readonly property real _rawBorderOp: Math.max(0, Math.min(1, Number(o.borderOpacity) || 0.25))
    readonly property real islandOpacity: frosted ? _rawIslandOp : Math.min(1, _rawIslandOp + 0.04)
    readonly property real menuOpacity: frosted ? _rawWindowOp : Math.min(1, _rawWindowOp + 0.04)
    readonly property bool islandFrosted: frosted && islandOpacity < 0.995
    readonly property bool menuFrosted: frosted && menuOpacity < 0.995
    readonly property real islandFrostStrength: islandFrosted ? Math.min(1, islandOpacity * 1.4) * (1 - islandOpacity) : 0
    readonly property real menuFrostStrength: menuFrosted ? Math.min(1, menuOpacity * 1.4) * (1 - menuOpacity) : 0

    readonly property color barBg: Qt.alpha(o.colorIslandBg, islandOpacity)
    readonly property color barPillBg: Qt.alpha(o.colorCapsule, 0.42)
    readonly property color islandBg: barBg
    readonly property color drawerBg: Qt.alpha(o.colorIslandBg, menuOpacity)
    readonly property color menuBg: drawerBg
    readonly property color cardBg: menuFrosted ? Qt.alpha(o.colorCardBg, Math.min(0.95, Math.max(0.55, menuOpacity * 0.95)))
                                                : o.colorCardBg
    readonly property color badgeFill: o.colorBadgeFill
    readonly property color badgeFg: o.colorForeground
    readonly property color workspaceActive: o.colorBadgeFill
    readonly property color accent: o.colorAccent
    readonly property color urgent: o.colorUrgent
    readonly property color capsule: o.colorCapsule
    readonly property color capsuleFg: contrastOn(o.colorCapsule)
    readonly property color text: o.colorText
    readonly property color textDim: Qt.alpha(o.colorText, 0.68)
    readonly property color textFaint: Qt.alpha(o.colorText, 0.42)
    readonly property color border: Qt.alpha(o.colorBorder, _rawBorderOp)
    readonly property color frostTint: Qt.alpha(o.colorText, 0.1)

    readonly property color sliderKnob: contrastOn(o.colorCardBg) === "#000000" ? "#FFFFFF" : o.colorText
    readonly property color islandBorder: compositeOver(barBg, border)
    readonly property color menuBorder: compositeOver(drawerBg, border)
    readonly property color surface: compositeOver(cardBg, Qt.alpha(o.colorText, 0.08))
    readonly property color surfaceHover: compositeOver(surface, Qt.alpha(o.colorText, 0.12))
    readonly property color badgeHover: Qt.lighter(o.colorBadgeFill, 1.12)
    readonly property color badgePressed: Qt.darker(o.colorBadgeFill, 1.15)
    readonly property color backdropDim: Qt.alpha("#000000", 0.35)
    readonly property color tagOccupied: occupiedShade(o.colorBadgeFill)
    readonly property color tagEmpty: Qt.alpha(o.colorText, 0.38)

    // ── Animations ──────────────────────────────────────────────
    readonly property bool animEnabled: o.animationsEnabled && o.animationSpeed > 0
    readonly property int durFast: dur(130)
    readonly property int durNormal: dur(220)
    readonly property int durSlow: dur(320)
    readonly property int easing: Easing.OutCubic

    function dur(ms) { return animEnabled ? Math.round(ms * o.animationSpeed) : 0; }

    function compositeOver(bg, fg) {
        const a = fg.a + bg.a * (1 - fg.a);
        if (a <= 0) return "transparent";
        const k = bg.a * (1 - fg.a);
        return Qt.rgba((fg.r * fg.a + bg.r * k) / a,
                       (fg.g * fg.a + bg.g * k) / a,
                       (fg.b * fg.a + bg.b * k) / a, a);
    }

    function contrastOn(bg) {
        const c = Qt.alpha(bg, 1.0);
        const luminance = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
        return luminance > 0.55 ? "#1A1A1A" : "#FFFFFF";
    }

    function occupiedShade(base) {
        const c = Qt.alpha(base, 1.0);
        const h = c.hslHue < 0 ? 0 : c.hslHue;
        const s = Math.min(1, c.hslSaturation * 1.15);
        const l = c.hslLightness < 0.35 ? Math.min(0.62, c.hslLightness + 0.16)
                                        : Math.max(0.28, Math.min(0.58, c.hslLightness - 0.18));
        return Qt.hsla(h, s, l, 0.85);
    }

    // ── Icons ───────────────────────────────────────────────────
    readonly property var iconPacks: ["default", "minimal"]
    readonly property var iconNames: [
        "arch", "bolt", "camera", "dnd",
        "settings", "apps", "search", "spotify", "prev", "play", "pause", "next",
        "speaker", "speaker-low", "speaker-mute", "mic", "mic-mute", "brightness",
        "wifi", "wifi-low", "wifi-off", "ethernet", "bluetooth", "bluetooth-off",
        "battery-full", "battery-half", "battery-low", "battery-charging",
        "cpu", "ram", "gpu", "clipboard", "keyboard", "calendar", "power", "lock", "reboot", "logout", "suspend",
        "chevron-left", "chevron-right", "check", "refresh", "close", "bell", "dashboard", "dock", "monitor", "paintbrush", "cursor", "usb",
        "weather-sun", "weather-moon", "weather-partly", "weather-cloud",
        "weather-fog", "weather-rain", "weather-snow", "weather-storm"
    ]
    readonly property string iconPack: iconPacks.indexOf(o.iconPack) >= 0 ? o.iconPack : "minimal"

    function _fileUrl(path) {
        return "file://" + encodeURI(String(path)).replace(/#/g, "%23").replace(/\?/g, "%3F");
    }

    function iconUrlFor(pack, name) {
        return _fileUrl(Quickshell.shellPath("assets/icons/" + pack + "/" + name + ".svg"));
    }
}
