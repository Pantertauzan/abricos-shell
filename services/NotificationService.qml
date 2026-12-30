pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Wayland

// Desktop notification daemon (DBus org.freedesktop.Notifications).
Singleton {
    id: root

    readonly property bool enabled: ConfigService.options.notificationsEnabled
    property bool dnd: false
    readonly property var popups: {
        const list = Array.from(loader.item?.trackedNotifications?.values ?? []);
        const shown = root.dnd
            ? list.filter(n => n && n.urgency === NotificationUrgency.Critical)
            : list;
        return shown.reverse().slice(0, root.maxPopups);
    }
    readonly property int maxPopups: Math.max(1, Math.min(10, ConfigService.options.notifMaxVisible))
    readonly property var history: _history

    property var _history: []
    property int _nextHistoryId: 1

    onDndChanged: {
        if (!root.dnd)
            return;
        for (const n of Array.from(loader.item?.trackedNotifications?.values ?? [])) {
            if (n && n.urgency !== NotificationUrgency.Critical)
                n.expire();
        }
    }

    function sendTest() {
        Quickshell.execDetached(["notify-send", "-a", "Abricos", "Test notification",
                                 "This is how your notifications look. Hover to keep it open."]);
    }

    function dismiss(n) {
        if (n) n.dismiss();
    }
    function expire(n) {
        if (n) n.expire();
    }
    function clearAll() {
        for (const n of Array.from(loader.item?.trackedNotifications?.values ?? []))
            n.dismiss();
    }
    function removeHistory(id) {
        root._history = root._history.filter(item => item.id !== id);
    }
    function clearHistory() {
        root.clearAll();
        root._history = [];
    }

    // ms until timeout; 0 = stays until dismissed (critical or freedesktop expireTimeout === 0).
    // Note: Quickshell passes D-Bus expire_timeout directly in milliseconds (e.g. 5000 for 5s),
    // even though its docs say seconds; values in (0, 100) are treated as seconds for forward compatibility.
    function timeoutMs(n) {
        if (!n || n.urgency === NotificationUrgency.Critical)
            return 0;
        const t = Number(n.expireTimeout);
        if (!isFinite(t) || t < 0)
            return Math.max(1000, Math.min(86400000, Number(ConfigService.options.notificationTimeout) || 6000));
        if (t === 0)
            return 0;
        const ms = t < 100 ? Math.round(t * 1000) : Math.round(t);
        return Math.max(1000, Math.min(86400000, ms));
    }

    function _fileUrl(path) {
        return "file://" + path.replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F");
    }

    function _normalizeId(raw) {
        return String(raw ?? "").trim().replace(/\.desktop$/i, "").toLowerCase();
    }

    function _cleanAlnum(raw) {
        return String(raw ?? "").toLowerCase().replace(/[^a-z0-9]+/g, "");
    }

    function _resolveIconString(raw) {
        const icon = String(raw ?? "").trim();
        if (icon === "")
            return "";
        if (icon.startsWith("/"))
            return root._fileUrl(icon);
        if (icon.startsWith("file:") || icon.startsWith("image:") || icon.startsWith("qrc:"))
            return icon;
        const stripped = icon.replace(/\.desktop$/i, "");
        const direct = Quickshell.iconPath(stripped, true);
        if (direct !== "")
            return direct;
        const lower = stripped.toLowerCase();
        if (lower !== stripped) {
            const low = Quickshell.iconPath(lower, true);
            if (low !== "")
                return low;
        }
        if (lower.indexOf(".") >= 0) {
            const parts = lower.split(".");
            for (let i = parts.length - 1; i >= 0; i--) {
                const seg = parts[i];
                if (seg.length >= 3 && seg !== "desktop" && seg !== "app" && seg !== "org"
                    && seg !== "com" && seg !== "net" && seg !== "io") {
                    const segIcon = Quickshell.iconPath(seg, true);
                    if (segIcon !== "")
                        return segIcon;
                }
            }
        }
        return "";
    }

    function _desktopEntryOf(meta) {
        if (!meta) return "";
        const direct = String(meta.desktopEntry ?? "").trim();
        if (direct !== "") return direct;
        try {
            const h = meta.hints;
            if (h && typeof h === "object") {
                const v = h["desktop-entry"] ?? h["desktop_entry"] ?? "";
                if (v) return String(v).trim();
            }
        } catch (e) {}
        return "";
    }

    function _collectHints(meta) {
        if (!meta) return [];
        const raw = [
            root._desktopEntryOf(meta),
            String(meta.appIcon ?? "").trim(),
            String(meta.appName ?? "").trim()
        ];
        const out = [];
        const seen = Object.create(null);
        for (let i = 0; i < raw.length; i++) {
            const s = raw[i];
            if (s === "" || s.startsWith("/") || s.startsWith("file:") || s.startsWith("image:") || s.startsWith("qrc:"))
                continue;
            const k = s.toLowerCase();
            if (!seen[k]) {
                seen[k] = true;
                out.push(s);
            }
        }
        return out;
    }

    function _entryMatchesHint(entry, norm, clean) {
        if (!entry) return 0;
        const id = root._normalizeId(entry.id);
        const wm = root._normalizeId(entry.startupClass);
        const name = String(entry.name ?? "").trim().toLowerCase();
        const icon = root._normalizeId(entry.icon);
        if ((id !== "" && id === norm) || (wm !== "" && wm === norm) || (name !== "" && name === norm))
            return 1;

        const idShort = id.indexOf(".") >= 0 ? id.slice(id.lastIndexOf(".") + 1) : id;
        const idClean = root._cleanAlnum(id);
        const idShortClean = root._cleanAlnum(idShort);
        const wmClean = root._cleanAlnum(wm);
        const nameClean = root._cleanAlnum(name);
        const iconClean = root._cleanAlnum(icon);

        if ((idShort !== "" && idShort === norm)
            || (icon !== "" && icon === norm)
            || (id !== "" && norm.length >= 3 && id.endsWith("." + norm)))
            return 2;

        if (clean.length >= 3
            && (idClean === clean || idShortClean === clean || wmClean === clean
                || nameClean === clean || iconClean === clean))
            return 2;

        if (clean.length >= 4
            && ((nameClean !== "" && (nameClean.startsWith(clean) || clean.startsWith(nameClean)))
                || (idClean !== "" && idClean.indexOf(clean) >= 0)))
            return 3;

        return 0;
    }

    function _findDesktopEntry(meta) {
        const hints = root._collectHints(meta);
        if (hints.length === 0)
            return null;

        if (typeof DesktopEntries.heuristicLookup === "function") {
            for (let i = 0; i < hints.length; i++) {
                try {
                    const found = DesktopEntries.heuristicLookup(hints[i]);
                    if (found && String(found.id ?? found.name ?? "") !== "")
                        return found;
                } catch (e) {}
            }
        }

        const allEntries = (AppService.apps ?? []).concat(Array.from(DesktopEntries.applications?.values ?? []));
        let tier2 = null;
        let tier3 = null;
        for (let h = 0; h < hints.length; h++) {
            const norm = root._normalizeId(hints[h]);
            const clean = root._cleanAlnum(norm);
            if (norm === "") continue;
            for (let i = 0; i < allEntries.length; i++) {
                const e = allEntries[i];
                const score = root._entryMatchesHint(e, norm, clean);
                if (score === 1) return e;
                if (score === 2 && !tier2) tier2 = e;
                else if (score === 3 && !tier3) tier3 = e;
            }
        }
        if (tier2) return tier2;
        if (tier3) return tier3;

        // Last resort: check running toplevels whose appId matches a hint and resolve their desktop entry.
        const tops = root._findDirectToplevels(meta);
        if (tops.length > 0 && typeof DesktopEntries.heuristicLookup === "function") {
            for (let i = 0; i < tops.length; i++) {
                const aid = String(tops[i]?.appId ?? "").trim();
                if (aid === "") continue;
                try {
                    const found = DesktopEntries.heuristicLookup(aid);
                    if (found) return found;
                } catch (e) {}
            }
        }
        return null;
    }

    function appIconSource(meta) {
        if (!meta)
            return "";
        const direct = root._resolveIconString(meta.appIcon);
        if (direct !== "")
            return direct;
        const entry = root._findDesktopEntry(meta);
        if (entry) {
            const fromEntry = AppService.iconSource(entry);
            if (fromEntry !== "")
                return fromEntry;
            const entryIcon = root._resolveIconString(entry.icon);
            if (entryIcon !== "")
                return entryIcon;
            const entryIdIcon = root._resolveIconString(entry.id);
            if (entryIdIcon !== "")
                return entryIdIcon;
        }
        const fromDesktop = root._resolveIconString(root._desktopEntryOf(meta));
        if (fromDesktop !== "")
            return fromDesktop;
        return root._resolveIconString(meta.appName);
    }

    function iconSource(n, allowEphemeral) {
        if (allowEphemeral !== false) {
            const img = String(n?.image ?? "").trim();
            if (img !== "")
                return img.startsWith("/") ? root._fileUrl(img) : img;
        }
        return root.appIconSource(n);
    }

    function _findDirectToplevels(meta) {
        const tops = ToplevelManager.toplevels?.values ?? [];
        if (!tops || tops.length === 0)
            return [];
        const hints = root._collectHints(meta);
        if (hints.length === 0)
            return [];

        const t1 = [], t2 = [], t3 = [];
        for (let i = 0; i < tops.length; i++) {
            const top = tops[i];
            if (!top) continue;
            const appId = root._normalizeId(top.appId);
            const appShort = appId.indexOf(".") >= 0 ? appId.slice(appId.lastIndexOf(".") + 1) : appId;
            const appClean = root._cleanAlnum(appShort);
            const appFullClean = root._cleanAlnum(appId);
            const title = String(top.title ?? "").toLowerCase();

            let best = 0;
            for (let h = 0; h < hints.length; h++) {
                const norm = root._normalizeId(hints[h]);
                const clean = root._cleanAlnum(norm);
                if (norm === "") continue;
                if (appId !== "" && (appId === norm || appShort === norm)) {
                    best = 1;
                    break;
                }
                if (appId !== "" && ((clean.length >= 3 && (appClean === clean || appFullClean === clean))
                    || (norm.length >= 3 && (appId.endsWith("." + norm) || appId.startsWith(norm + "-"))))) {
                    if (best === 0 || best > 2) best = 2;
                } else if (norm.length >= 4 && title !== "" && title.indexOf(norm) >= 0) {
                    if (best === 0) best = 3;
                }
            }
            if (best === 1) t1.push(top);
            else if (best === 2) t2.push(top);
            else if (best === 3) t3.push(top);
        }
        return t1.length > 0 ? t1 : (t2.length > 0 ? t2 : t3);
    }

    function openNotificationApp(nOrMeta) {
        if (!nOrMeta)
            return false;
        let acted = false;

        // 1) Invoke the freedesktop "default" action when present (jumps messaging apps to the exact chat/tab).
        try {
            const acts = Array.from(nOrMeta.actions ?? []);
            const def = acts.find(a => a && a.identifier === "default");
            if (def && typeof def.invoke === "function") {
                def.invoke();
                acted = true;
            }
        } catch (e) {}

        // 2) Focus/unminimize the matching running window on Wayland (since Wayland doesn't auto-focus on D-Bus invoke).
        const entry = root._findDesktopEntry(nOrMeta);
        let matches = entry ? DockService.matchingToplevels(entry) : [];
        if (matches.length === 0)
            matches = root._findDirectToplevels(nOrMeta);

        if (matches.length > 0) {
            let target = matches[0];
            const summaryLower = String(nOrMeta.summary ?? "").trim().toLowerCase();
            if (matches.length > 1 && summaryLower.length >= 3) {
                const byTitle = matches.find(t => t && String(t.title ?? "").toLowerCase().indexOf(summaryLower) >= 0);
                if (byTitle) target = byTitle;
            }
            if (target.minimized)
                target.minimized = false;
            if (typeof target.activate === "function")
                target.activate();
            return true;
        }

        // 3) If no window is currently open, launch the resolved desktop entry.
        if (entry) {
            AppService.launch(entry);
            return true;
        }

        return acted;
    }

    // Escapes raw text while preserving basic freedesktop markup (<b>, <i>, <u>, <br>) and stripping <img>.
    function formatBody(raw) {
        const s = String(raw ?? "");
        if (s === "")
            return "";
        const stripped = s.replace(/<img\b[^>]*>/gi, "").replace(/<\/?a\b[^>]*>/gi, "");
        return stripped
            .replace(/&(?!(?:amp|lt|gt|quot|apos|#\d+|#x[0-9a-fA-F]+);)/g, "&amp;")
            .replace(/<(?!\/?(?:b|i|u|br)\b\s*\/?>)/gi, "&lt;");
    }

    function _recordHistory(n) {
        if (!n)
            return;
        const entry = {
            id: root._nextHistoryId++,
            appName: String(n.appName || "Notification"),
            desktopEntry: root._desktopEntryOf(n),
            appIcon: String(n.appIcon ?? ""),
            summary: String(n.summary ?? ""),
            body: String(n.body ?? ""),
            iconSource: root.iconSource(n, false),
            timeText: Qt.formatDateTime(new Date(), "HH:mm"),
            critical: n.urgency === NotificationUrgency.Critical
        };
        root._history = [entry].concat(root._history).slice(0, 30);
    }

    LazyLoader {
        id: loader
        active: root.enabled

        NotificationServer {
            bodySupported: true
            bodyMarkupSupported: true
            actionsSupported: true
            imageSupported: true
            onNotification: n => {
                root._recordHistory(n);
                if (root.dnd && n.urgency !== NotificationUrgency.Critical) {
                    n.expire();
                    return;
                }
                n.tracked = true;
                const all = Array.from(trackedNotifications?.values ?? []);
                const nonCrit = all.filter(x => x && x.urgency !== NotificationUrgency.Critical);
                let dropNorm = nonCrit.length - root.maxPopups;
                for (let i = 0; i < nonCrit.length && dropNorm > 0; i++) {
                    if (nonCrit[i] !== n) {
                        nonCrit[i].expire();
                        dropNorm--;
                    }
                }
                const crit = all.filter(x => x && x.urgency === NotificationUrgency.Critical);
                let dropCrit = crit.length - Math.max(root.maxPopups, 10);
                for (let i = 0; i < crit.length && dropCrit > 0; i++) {
                    if (crit[i] !== n) {
                        crit[i].expire();
                        dropCrit--;
                    }
                }
            }
        }
    }
}
