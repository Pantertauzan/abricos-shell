pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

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

    function iconSource(n, allowEphemeral) {
        if (allowEphemeral !== false) {
            const img = String(n?.image ?? "");
            if (img !== "")
                return img.startsWith("/") ? root._fileUrl(img) : img;
        }
        const icon = String(n?.appIcon ?? "");
        if (icon === "")
            return "";
        if (icon.startsWith("/"))
            return root._fileUrl(icon);
        return icon.startsWith("file:") || icon.startsWith("image:") ? icon : Quickshell.iconPath(icon, true);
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
