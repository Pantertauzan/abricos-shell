pragma Singleton

import QtQuick
import Quickshell
import "ConfigDefaults.js" as Defaults

// Derived, read-only design tokens for Quicky Shell.
// Visual code reads ONLY from here (never raw hex values).
Singleton {
    id: root

    readonly property var o: ConfigService.options

    readonly property real scale: {
        const s = Number(o.uiScale);
        return Math.max(0.5, Math.min(2.0, isFinite(s) && s > 0 ? s : 1.0));
    }

    // ── Bar & attached/floating drawer geometry ─────────────────
    readonly property bool barAtBottom: String(o.barPosition ?? "top").toLowerCase() === "bottom"
    readonly property string barPosition: barAtBottom ? "bottom" : "top"
    readonly property bool floatingBar: String(o.barStyle ?? "full").toLowerCase() === "floating"
    readonly property bool floatingDrawers: floatingBar || String(o.drawerStyle ?? "connected").toLowerCase() === "floating"
    readonly property bool squareJoinedCorners: o.joinedBoxesSquare !== false
    readonly property int barHeight: Math.round(Math.max(28, Math.min(44, o.barHeight)) * scale)
    readonly property int edgeMargin: floatingBar ? Math.round(6 * scale) : 0
    readonly property int barOuterHeight: barHeight + edgeMargin * 2
    readonly property int floatingGap: floatingDrawers ? (floatingBar ? edgeMargin : Math.round(8 * scale)) : 0
    readonly property int drawerBarGap: floatingDrawers ? (floatingBar ? 0 : floatingGap) : 0
    readonly property int islandSpacing: Math.round(Math.max(0, o.islandSpacing) * scale)
    readonly property int sliderThickness: Math.max(6, Math.min(24, o.sliderThickness))
    readonly property int islandPadding: Math.max(2, Math.round(barHeight * 0.10))
    readonly property int badgeHeight: barHeight - 2 * islandPadding
    readonly property int badgeRadiusMax: 15
    readonly property int _badgeRadiusMaxPx: Math.max(1, Math.round(badgeRadiusMax * scale))
    readonly property int barItemRadiusMax: Math.max(4, Math.floor(badgeHeight * 0.32))
    readonly property int barItemRadius: Math.max(0, Math.min(Math.round(o.barItemRadius * scale), barItemRadiusMax))
    readonly property int badgeRadius: Math.max(0, Math.min(Math.round(o.badgeRadius * scale), _badgeRadiusMaxPx))
    readonly property int islandRadius: Math.max(0, Math.min(Math.round(o.islandRadius * scale), 30))
    readonly property int barIslandRadius: Math.min(Math.round(barHeight / 2), Math.max(barItemRadius, islandRadius))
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
    readonly property int fontWeight: Font.DemiBold
    readonly property int fontSize: Math.max(9, Math.round(badgeHeight * 0.52 * _rawFontScale))
    readonly property int menuFontSize: Math.round(13 * fontScale)
    readonly property int menuFontSizeSmall: Math.round(11 * fontScale)
    readonly property int menuFontSizeLarge: Math.round(16 * fontScale)
    readonly property int menuFontSizeHuge: Math.round(30 * fontScale)

    // ── Menu geometry ───────────────────────────────────────────
    readonly property int windowPadding: Math.max(6, Math.min(28, o.windowPadding))
    readonly property int menuPadding: Math.round(windowPadding * fontScale)
    readonly property int menuSpacing: Math.round(Math.max(4, windowPadding * (10 / 14)) * fontScale)
    readonly property int joinedGap: squareJoinedCorners ? Math.max(2, Math.round(3 * scale)) : Math.max(6, Math.round(8 * scale))
    readonly property int menuRadius: Math.round(Math.max(0, Math.min(26, o.islandRadius)) * scale)
    readonly property int menuRowHeight: Math.round(34 * fontScale)
    readonly property int menuIconSize: Math.round(18 * fontScale)
    readonly property int menuWidth: Math.round(320 * fontScale)
    readonly property int menuGap: Math.max(4, Math.round(6 * scale))

    // ── Notifications ───────────────────────────────────────────
    readonly property int notifWidth: Math.round(Math.max(240, Math.min(640, o.notifWidth)) * fontScale)
    readonly property int notifRadius: menuRadius
    readonly property int notifMinHeight: Math.round(72 * fontScale)

    // ── Colors (solid surfaces, no blur/opacity) ────────────────
    readonly property bool frosted: false
    readonly property real _rawBorderOp: Math.max(0, Math.min(1, Number(o.borderOpacity) || 0.25))
    readonly property real islandOpacity: 1.0
    readonly property real menuOpacity: 1.0
    readonly property bool islandFrosted: false
    readonly property bool menuFrosted: false
    readonly property real islandFrostStrength: 0
    readonly property real menuFrostStrength: 0

    readonly property color barBg: o.colorIslandBg
    readonly property color islandBg: barBg
    readonly property color drawerBg: o.colorIslandBg
    readonly property color menuBg: drawerBg
    readonly property color cardBg: o.colorCardBg
    readonly property color barPillBg: contrastOn(barBg) !== "#FFFFFF"
        ? compositeOver(barBg, Qt.alpha(o.colorText, 0.09))
        : compositeOver(cardBg, Qt.alpha(o.colorText, 0.06))
    readonly property color barPillHoverBg: compositeOver(barPillBg, Qt.alpha(o.colorText, 0.10))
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
    readonly property color borderBase: o.colorBorder
    readonly property color border: Qt.alpha(o.colorBorder, _rawBorderOp)
    readonly property color cardBorder: contrastOn(cardBg) !== "#FFFFFF"
        ? compositeOver(borderBase, Qt.alpha(text, 0.16))
        : compositeOver(borderBase, Qt.alpha(text, 0.24))
    readonly property color frostTint: Qt.alpha(o.colorText, 0.1)

    readonly property color sliderKnob: contrastOn(o.colorCardBg) === "#000000" ? "#FFFFFF" : o.colorText
    readonly property color islandBorder: compositeOver(barBg, Qt.alpha(o.colorText, 0.09))
    readonly property color menuBorder: compositeOver(drawerBg, Qt.alpha(o.colorText, 0.09))
    readonly property color surface: compositeOver(cardBg, Qt.alpha(o.colorText, 0.08))
    readonly property color surfaceStrong: compositeOver(cardBg, Qt.alpha(o.colorText, 0.14))
    readonly property color surfaceHover: compositeOver(surface, Qt.alpha(o.colorText, 0.12))
    readonly property color cutoutBg: cardBg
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
    readonly property int durDrawerOpen: o.animationsEnabled ? 110 : 0
    readonly property int durDrawerClose: o.animationsEnabled ? 85 : 0
    readonly property int easing: Easing.OutCubic

    function dur(ms) {
        const spd = Math.max(0.25, Math.min(3.0, Number(o.animationSpeed) || 1.0));
        return animEnabled ? Math.max(16, Math.round(ms / spd)) : 0;
    }

    function compositeOver(bg, fg) {
        const b = (bg && bg.r !== undefined) ? bg : Qt.color(bg);
        const f = (fg && fg.r !== undefined) ? fg : Qt.color(fg);
        const a = f.a + b.a * (1 - f.a);
        if (!isFinite(a) || a <= 0) return "transparent";
        const k = b.a * (1 - f.a);
        return Qt.rgba((f.r * f.a + b.r * k) / a,
                       (f.g * f.a + b.g * k) / a,
                       (f.b * f.a + b.b * k) / a, a);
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
        "speaker", "speaker-low", "speaker-mute", "mic", "mic-mute", "brightness", "kbd-brightness",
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
