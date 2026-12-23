pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland
import "ConfigDefaults.js" as Defaults

// Persisted bottom App Dock state: pinned desktop entries, visibility mode (off | start | always), flush geometry,
// and smart ToplevelManager matching (focus existing window/workspace on click, new instance with Ctrl).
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

    function _basename(tok) {
        const s = String(tok ?? "").trim();
        const slash = s.lastIndexOf("/");
        return (slash >= 0 ? s.slice(slash + 1) : s).toLowerCase();
    }

    function _cleanAlnum(s) {
        return String(s ?? "").toLowerCase().replace(/[^a-z0-9]/g, "");
    }

    function _entryTokens(entry) {
        const id = root.normalizeId(entry?.id);
        const dotIdx = id.lastIndexOf(".");
        const idShort = dotIdx >= 0 ? id.slice(dotIdx + 1) : id;
        const wmClass = root.normalizeId(entry?.startupClass ?? entry?.startupWmClass ?? "");
        const nameClean = root._cleanAlnum(entry?.name ?? "");
        const idShortClean = root._cleanAlnum(idShort);
        let exec = "";
        let flatpakId = "";
        const cmd = entry?.command;
        if (cmd && cmd.length > 0) {
            const wrappers = { env: 1, sh: 1, bash: 1, dash: 1, uwsm: 1, gamemoderun: 1, "prime-run": 1, setsid: 1, nohup: 1 };
            for (let i = 0; i < cmd.length; i++) {
                const raw = String(cmd[i] ?? "").trim();
                if (raw === "" || raw.indexOf("=") > 0) continue;
                const base = root._basename(raw);
                if (wrappers[base]) continue;
                if (base === "app" && i > 0 && root._basename(cmd[i - 1]) === "uwsm") continue;
                if (base === "flatpak") {
                    for (let j = i + 1; j < cmd.length; j++) {
                        const arg = String(cmd[j] ?? "").trim();
                        if (arg === "" || arg === "run" || arg.startsWith("-")) continue;
                        if (arg.indexOf(".") > 0) flatpakId = arg.toLowerCase();
                        break;
                    }
                }
                exec = base;
                break;
            }
        }
        const execStem = exec.replace(/-(bin|launcher|wayland|stable|beta|nightly|desktop|gtk|qt)$/, "");
        return { id, idShort, idShortClean, wmClass, exec, execStem, flatpakId, nameClean };
    }

    function matchingToplevels(entry) {
        if (!entry) return [];
        const model = ToplevelManager.toplevels;
        const tops = model ? (model.values ?? []) : [];
        if (!tops || tops.length === 0) return [];
        const tok = root._entryTokens(entry);
        const key = root.entryKey(entry);
        const t1 = [], t2 = [], t3 = [];

        for (let i = 0; i < tops.length; i++) {
            const top = tops[i];
            if (!top) continue;
            const appId = String(top.appId ?? "").trim().toLowerCase();
            if (appId === "") continue;
            const dot = appId.lastIndexOf(".");
            const appShort = dot >= 0 ? appId.slice(dot + 1) : appId;
            const appClean = root._cleanAlnum(appShort);

            let exact = false;
            if ((tok.id !== "" && appId === tok.id)
                || (tok.wmClass !== "" && appId === tok.wmClass)
                || (tok.exec !== "" && appId === tok.exec)
                || (tok.flatpakId !== "" && appId === tok.flatpakId)) {
                exact = true;
            } else if (typeof DesktopEntries.heuristicLookup === "function") {
                try {
                    const found = DesktopEntries.heuristicLookup(top.appId);
                    if (found && root.entryKey(found) === key) exact = true;
                } catch (e) {}
            }
            if (exact) { t1.push(top); continue; }

            let near = false;
            if ((tok.id !== "" && appShort === tok.id)
                || (tok.idShort !== "" && appShort === tok.idShort)
                || (tok.wmClass !== "" && appShort === tok.wmClass)
                || (tok.exec !== "" && (appShort === tok.exec || appShort === tok.execStem))
                || (tok.execStem !== "" && appShort === tok.execStem)
                || (tok.id !== "" && tok.id.endsWith("." + appId))
                || (tok.nameClean.length >= 3 && appClean === tok.nameClean)
                || (tok.idShortClean.length >= 3 && appClean === tok.idShortClean)) {
                near = true;
            }
            if (near) { t2.push(top); continue; }

            if (appId.length >= 3
                && ((tok.exec !== "" && appId.startsWith(tok.exec + "-"))
                    || (tok.idShort !== "" && appId.startsWith(tok.idShort + "-")))) {
                t3.push(top);
            }
        }
        return t1.length > 0 ? t1 : (t2.length > 0 ? t2 : t3);
    }

    function runningCount(entry) {
        return root.matchingToplevels(entry).length;
    }

    function isFocused(entry) {
        const active = ToplevelManager.activeToplevel;
        if (!active || !entry) return false;
        const matches = root.matchingToplevels(entry);
        return matches.indexOf(active) >= 0;
    }

    function activateOrLaunch(entry, forceNew) {
        if (!entry) return;
        if (!forceNew) {
            const matches = root.matchingToplevels(entry);
            if (matches.length > 0) {
                const active = ToplevelManager.activeToplevel;
                const curIdx = matches.findIndex(t => t.activated || t === active);
                const target = (curIdx >= 0 && matches.length > 1)
                    ? matches[(curIdx + 1) % matches.length]
                    : matches[0];
                if (target && typeof target.activate === "function") {
                    target.activate();
                    PopupService.close();
                    return;
                }
            }
        }
        AppService.launch(entry);
        PopupService.close();
    }

    function activateSlot(slot) {
        const idx = Math.floor(Number(slot)) - 1;
        if (!isFinite(idx) || idx < 0 || idx >= root.entries.length)
            return false;
        root.activateOrLaunch(root.entries[idx], false);
        return true;
    }

    function launch(entry) {
        if (!entry) return;
        AppService.launch(entry);
        PopupService.close();
    }
}
