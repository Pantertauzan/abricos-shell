pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "ConfigDefaults.js" as Defaults
import "ThemeStore.js" as Store

// Color presets: built-in themes from <shell>/themes/*.json + user custom themes stored
// inside the single ~/.config/quicky/config.json (`customThemes`) so everything shares in 1 file.
Singleton {
    id: root

    readonly property var names: _names
    readonly property var presets: _presets
    readonly property int version: _version
    readonly property bool saving: false
    readonly property string lastError: _lastError
    readonly property string themesDir: Quickshell.shellPath("themes")
    readonly property string _scriptPath: Quickshell.shellPath("scripts/themes.sh")
    readonly property var _customThemesRef: ConfigService.options.customThemes

    property var _baseState: Store.initialState()
    property var _names: []
    property var _presets: ({})
    property var _slugs: ({})
    property var _wallpapers: ({})
    property int _version: 0
    property string _lastSig: ""
    property string _lastError: ""

    signal themeSaved(string name)

    function get(name) { return root._presets[name] ?? null; }
    function wallpaperRaw(name) { return String(root._wallpapers[name] ?? "").trim(); }

    function resolveWallpaperPath(raw) {
        const w = String(raw ?? "").trim();
        if (w === "") return "";
        if (w.startsWith("~/")) {
            const home = Quickshell.env("HOME") || "";
            return home !== "" ? home + w.slice(1) : w;
        }
        return w.startsWith("/") ? w : Quickshell.shellPath(w);
    }

    function wallpaperPath(name) { return root.resolveWallpaperPath(root.wallpaperRaw(name)); }

    function wallpaperUrl(name) {
        const p = root.wallpaperPath(name);
        return p !== "" ? "file://" + p.replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F") : "";
    }

    function slugFor(rawName) { return Store.slugify(rawName); }

    function existingNameFor(rawName) {
        const slug = Store.slugify(rawName);
        if (slug === "") return "";
        for (const name of root._names)
            if (root._slugs[name] === slug) return name;
        return "";
    }

    function findMatchingPreset(currentColors) {
        return Store.findMatchingPreset(currentColors, root._names, root._presets, Defaults.colorKeys);
    }

    function clearError() { root._lastError = ""; }

    function _rebuild() {
        const custom = Defaults.toPlain(ConfigService.options.customThemes ?? []);
        const merged = Store.mergeCustomThemes(root._baseState, custom, Defaults.values, Defaults.colorKeys);
        const sig = JSON.stringify([merged.names, merged.presets, merged.wallpapers]);
        if (sig === root._lastSig && root._names.length > 0)
            return;
        root._lastSig = sig;
        root._presets = merged.presets;
        root._slugs = merged.slugs;
        root._wallpapers = merged.wallpapers;
        root._names = merged.names;
        root._version += 1;
    }

    function reload() {
        if (root._names.length === 0)
            root._rebuild();
        if (listProc.running) return;
        listProc.command = ["bash", root._scriptPath, "list", root.themesDir];
        listProc.running = true;
    }

    function saveTheme(rawName, sourceOptions) {
        const name = Store.cleanName(rawName);
        const slug = Store.slugify(name);
        if (name === "" || slug === "") {
            root._lastError = "Enter a name with letters or numbers.";
            return false;
        }
        const colors = {};
        for (const k of Defaults.colorKeys)
            colors[k] = String(sourceOptions?.[k] ?? Defaults.values[k]).trim().toUpperCase();
        const existing = root.existingNameFor(name);
        const rawWall = (existing !== "" ? root.wallpaperRaw(existing) : "")
            || String(sourceOptions?.themeWallpaper ?? "").trim();
        const wall = Defaults.portablePath(rawWall, Quickshell.env("HOME"));
        const curList = Defaults.toPlain(ConfigService.options.customThemes ?? []);
        const nextList = Store.upsertCustomTheme(curList, name, colors, Defaults.colorKeys, wall);
        if (!nextList) {
            root._lastError = "Could not save theme.";
            return false;
        }
        root._lastError = "";
        ConfigService.set("customThemes", nextList);
        ConfigService.set("themePreset", name);
        ConfigService.saveNow();
        root._rebuild();
        root.themeSaved(name);
        return true;
    }

    function _applyLoaded(text) {
        const res = Store.parseListOutput(text, Defaults.values, Defaults.colorKeys);
        for (const w of res.warnings) console.warn("[ThemePresets]", w);
        if (res.names.length > 0)
            root._baseState = res;
        root._rebuild();
    }

    Component.onCompleted: {
        root._baseState = Store.initialState();
        root._rebuild();
        root.reload();
    }

    on_CustomThemesRefChanged: root._rebuild()

    Connections {
        target: ConfigService
        function onConfigLoaded() { root._rebuild(); }
    }

    Process {
        id: listProc
        stdout: StdioCollector { onStreamFinished: root._applyLoaded(this.text) }
        stderr: StdioCollector {
            onStreamFinished: {
                const err = String(this.text || "").trim();
                if (err !== "") console.warn("[ThemePresets]", err);
            }
        }
    }
}
