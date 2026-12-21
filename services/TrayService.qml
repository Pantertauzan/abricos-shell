pragma Singleton

import Quickshell
import Quickshell.Services.SystemTray

// System tray items via Quickshell's built-in StatusNotifierWatcher (DBus).
Singleton {
    id: root

    readonly property var model: SystemTray.items
    readonly property var items: SystemTray.items.values ?? []
    readonly property int count: items.length
    readonly property bool hasItems: count > 0

    function labelFor(item) {
        if (!item)
            return "";
        const tip = String(item.tooltipTitle ?? "").trim();
        if (tip !== "")
            return tip;
        const title = String(item.title ?? "").trim();
        if (title !== "")
            return title;
        const id = String(item.id ?? "").trim();
        return id !== "" ? id : "App";
    }

    function subtitleFor(item) {
        if (!item)
            return "";
        const desc = String(item.tooltipDescription ?? "").trim();
        if (desc === "" || desc === root.labelFor(item))
            return "";
        return desc;
    }

    function needsAttention(item) {
        return item !== null && item !== undefined && item.status === Status.NeedsAttention;
    }

    function contains(item) {
        return item !== null && item !== undefined && root.items.indexOf(item) >= 0;
    }
}
