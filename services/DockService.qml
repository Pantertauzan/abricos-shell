pragma Singleton

import Quickshell
import "ConfigDefaults.js" as Defaults

// Persisted bottom App Dock state: pinned desktop entries, visibility mode (off | start | always), and flush geometry.
Singleton {
    id: root

    readonly property string mode: {
        const m = String(ConfigService.options.dockMode ?? "start").trim().toLowerCase();
        return (m === "off" || m === "always" || m === "start") ? m : "start";
    }
    readonly property int iconSize: Math.max(36, Math.min(64, Math.round(Number(ConfigService.options.dockIconSize) || 48)))

    readonly property var appIds: {
        const raw = Defaults.toPlain(ConfigService.options.dockApps || []);
        const out = [];
        const seen = Object.create(null);
        for (let i = 0; i < raw.length; i++) {
            const k = root.normalizeId(raw[i]);
            if (k !== "" && !seen[k]) {
                seen[k] = true;
                out.push(k);
            }
        }
        return out;
    }

    readonly property var entries: {
        const ids = root.appIds;
        if (ids.length === 0) return [];
        const byId = Object.create(null);
        const apps = AppService.apps;
        for (let i = 0; i < apps.length; i++) {
            const e = apps[i];
            const k = root.entryKey(e);
            if (k !== "" && !byId[k]) byId[k] = e;
        }
        const out = [];
        for (let j = 0; j < ids.length; j++) {
            const entry = byId[ids[j]];
            if (entry) out.push(entry);
        }
        return out;
    }

    readonly property bool hasApps: entries.length > 0
    readonly property bool active: mode !== "off" && hasApps

    readonly property int tileSize: Math.round(iconSize * Theme.fontScale)
    readonly property int pillPad: Math.round(10 * Theme.fontScale)
    readonly property int tileGap: Math.round(10 * Theme.fontScale)
    readonly property int bottomMargin: 0
    readonly property int pillWidth: hasApps
        ? entries.length * tileSize + Math.max(0, entries.length - 1) * tileGap + pillPad * 2 : 0
    readonly property int pillHeight: hasApps ? tileSize + pillPad * 2 : 0
    readonly property int reservedBottom: active ? pillHeight + Math.round(6 * Theme.fontScale) : 0

    function normalizeId(raw) {
        return String(raw ?? "").trim().replace(/\.desktop$/i, "").toLowerCase();
    }

    function entryKey(entry) {
        if (!entry) return "";
        const id = root.normalizeId(entry.id);
        return id !== "" ? id : root.normalizeId(entry.name);
    }

    function shownOnScreen(screenName) {
        if (!root.active || !screenName) return false;
        if (root.mode === "always") return true;
        if (PopupService.isOpen(PopupService.makeId("start", screenName))) return true;
        return !MangoService.hasWindowsOnMonitor(screenName);
    }

    function isPinned(entry) {
        const k = root.entryKey(entry);
        return k !== "" && root.appIds.indexOf(k) >= 0;
    }

    function setMode(m) {
        const clean = (m === "off" || m === "always" || m === "start") ? m : "start";
        ConfigService.set("dockMode", clean);
        ConfigService.saveNow();
    }

    function setIconSize(sz) {
        const clamped = Math.max(36, Math.min(64, Math.round(Number(sz) || 48)));
        ConfigService.set("dockIconSize", clamped);
    }

    function _commitIds(next) {
        ConfigService.set("dockApps", next);
        ConfigService.saveNow();
    }

    function toggleApp(entry) {
        const k = root.entryKey(entry);
        if (k === "") return;
        const cur = root.appIds.slice();
        const idx = cur.indexOf(k);
        if (idx >= 0) cur.splice(idx, 1);
        else cur.push(k);
        root._commitIds(cur);
    }

    function removeEntry(entry) {
        const k = root.entryKey(entry);
        if (k === "") return;
        root._commitIds(root.appIds.filter(x => x !== k));
    }

    function moveEntry(entry, delta) {
        const step = Math.trunc(Number(delta));
        if (!isFinite(step) || step === 0) return;
        const k = root.entryKey(entry);
        const visibleKeys = root.entries.map(e => root.entryKey(e));
        const visIdx = visibleKeys.indexOf(k);
        const visDst = visIdx + step;
        if (visIdx < 0 || visDst < 0 || visDst >= visibleKeys.length) return;
        const neighborKey = visibleKeys[visDst];
        const cur = root.appIds.slice();
        const idx = cur.indexOf(k);
        const dst = cur.indexOf(neighborKey);
        if (idx < 0 || dst < 0) return;
        cur.splice(idx, 1);
        cur.splice(dst, 0, k);
        root._commitIds(cur);
    }

    function clearApps() { root._commitIds([]); }

    function launch(entry) {
        if (!entry) return;
        AppService.launch(entry);
        PopupService.close();
    }
}
