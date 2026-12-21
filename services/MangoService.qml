pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// MangoWM state from `mmsg watch all-monitors` (one full JSON snapshot per line).
Singleton {
    id: root

    readonly property bool available: _available
    readonly property string focusedMonitor: _focusedMonitor
    readonly property string keyboardLayout: _keyboardLayout

    property bool _available: false
    readonly property var _raw: ({ data: ({}) })
    property int _tagsRev: 0
    property int _titlesRev: 0
    property string _lastTagsSig: ""
    property string _lastTitlesSig: ""
    property string _focusedMonitor: ""
    property string _keyboardLayout: ""
    property int _fallbackActive: 1
    property string _lastLine: ""
    property int _backoff: 3000
    property bool _warnedStop: false
    property bool _warnedParse: false

    // Non-reactive lookup via constant holder so window title churn never rebuilds TagBar.
    function _monitorRaw(name) {
        const m = root._raw.data;
        return (name && Object.prototype.hasOwnProperty.call(m, name)) ? m[name] : null;
    }

    function _tagCount() {
        const raw = Math.round(Number(ConfigService.options.tagCount));
        return Math.max(1, Math.min(9, isNaN(raw) ? 9 : raw));
    }

    function tagsForMonitor(screenName) {
        void root._tagsRev;
        const count = root._tagCount();
        const mon = root.available ? root._monitorRaw(screenName) : null;
        const fallback = Math.max(1, Math.min(count, root._fallbackActive));
        const out = [];
        for (let i = 1; i <= count; i++) {
            const t = mon ? (mon.tagsByIndex[i] ?? null) : null;
            const exists = mon ? i <= mon.tagNum : true;
            const active = mon ? exists && (!!t?.active || mon.activeTags.indexOf(i) >= 0) : i === fallback;
            const urgent = exists && !!t?.urgent;
            const clients = exists ? (t?.clients ?? 0) : 0;
            const occupied = clients > 0;
            const state = urgent && !active ? "urgent" : active ? "active" : occupied ? "occupied" : "empty";
            out.push({ index: i, label: String(i), state, active, urgent, occupied, clients, exists });
        }
        return out;
    }

    function activeTitleForMonitor(screenName) {
        void root._titlesRev;
        return root._monitorRaw(screenName)?.title ?? "";
    }

    function hasWindowsOnMonitor(screenName) {
        void root._tagsRev;
        const mon = root.available ? root._monitorRaw(screenName) : null;
        if (!mon) return false;
        const active = mon.activeTags ?? [];
        for (let i = 0; i < active.length; i++)
            if ((mon.tagsByIndex[active[i]]?.clients ?? 0) > 0) return true;
        return false;
    }

    function switchTag(screenName, tagIndex) {
        const n = Math.round(Number(tagIndex));
        const mon = root.available ? root._monitorRaw(screenName) : null;
        if (!(n >= 1 && n <= root._tagCount() && (!mon || n <= mon.tagNum))) return;
        if (!mon) root._fallbackActive = n;
        root.dispatch(!screenName || screenName === root.focusedMonitor
            ? "view," + n + ",0"
            : "viewcrossmon," + n + ",^" + root._escapeRegex(screenName) + "$");
    }

    function cycleTag(screenName, delta) {
        const target = screenName || root.focusedMonitor;
        const mon = root.available ? root._monitorRaw(target) : null;
        const maxTags = mon ? Math.min(root._tagCount(), Math.max(1, mon.tagNum)) : root._tagCount();
        if (maxTags <= 1) return;
        const cur = Math.max(1, Math.min(maxTags, Number(mon ? (mon.activeTags[0] ?? 1) : root._fallbackActive) || 1));
        const step = (Number(delta) || 1) >= 0 ? 1 : -1;
        root.switchTag(target, ((cur - 1 + step + maxTags) % maxTags) + 1);
    }

    function dispatch(command) {
        const cmd = String(command ?? "").trim();
        if (cmd === "") return;
        if (root.available) Quickshell.execDetached(["mmsg", "dispatch", cmd]);
        else console.info("[MangoService] dry-run (mmsg unavailable): mmsg dispatch", cmd);
    }

    function _escapeRegex(s) { return String(s).replace(/[.*+?^${}()|[\]\\]/g, "\\$&"); }
    function _warnParse(msg) { if (!root._warnedParse) console.warn("[MangoService]", msg); root._warnedParse = true; }

    function _handleLine(line) {
        const s = String(line ?? "").trim();
        if (s === "" || s === root._lastLine) return;
        root._lastLine = s;
        let data = null;
        try { data = JSON.parse(s); }
        catch (e) { root._warnParse("unparsable mmsg line: " + s.slice(0, 120)); return; }
        if (data?.error !== undefined) root._warnParse("mmsg error: " + data.error);
        else if (Array.isArray(data?.monitors)) root._applySnapshot(data.monitors);
    }

    function _applySnapshot(list) {
        const map = {};
        let focused = "", tagsSig = "", titlesSig = "";
        for (const m of list) {
            if (typeof m?.name !== "string" || m.name === "") continue;
            const rawTags = Array.isArray(m.tags) ? m.tags : [], tagsByIndex = {};
            const tagNum = Number(m.tag_num ?? rawTags.length) || rawTags.length;
            const activeTags = Array.isArray(m.active_tags) ? m.active_tags.map(Number) : [];
            tagsSig += m.name + ":" + tagNum + ":" + activeTags.join(",") + "|";
            for (const t of rawTags) {
                const idx = Number(t?.index ?? 0);
                if (idx > 0) {
                    const a = !!t?.is_active, u = !!t?.is_urgent, c = Math.max(0, Number(t?.client_count ?? 0) || 0);
                    tagsByIndex[idx] = { index: idx, active: a, urgent: u, clients: c };
                    tagsSig += idx + (a ? "A" : "") + (u ? "U" : "") + (c > 0 ? "O" : "") + ";";
                }
            }
            const client = m.active_client ?? {};
            const title = String(client.title ?? ""), appId = String(client.appid ?? "");
            titlesSig += m.name + "\u0001" + title + "\u0001" + appId + "\u0002";
            map[m.name] = {
                name: m.name, active: !!m.active, tagNum: tagNum, activeTags: activeTags,
                tagsByIndex: tagsByIndex, title: title, appId: appId, keyboardLayout: String(m.keyboardlayout ?? "")
            };
            if (m.active && focused === "") focused = m.name;
        }
        const names = Object.keys(map);
        if (focused === "")
            focused = names.indexOf(root._focusedMonitor) >= 0 ? root._focusedMonitor : (names[0] ?? "");
        root._raw.data = map;
        if (tagsSig !== root._lastTagsSig) { root._lastTagsSig = tagsSig; root._tagsRev++; }
        if (titlesSig !== root._lastTitlesSig) { root._lastTitlesSig = titlesSig; root._titlesRev++; }
        root._focusedMonitor = focused;
        root._keyboardLayout = map[focused]?.keyboardLayout ?? "";
        root._backoff = 3000; root._warnedStop = false; root._available = true;
    }

    function _onWatcherStopped() {
        const last = Number(root._monitorRaw(root._focusedMonitor)?.activeTags?.[0] ?? 0);
        if (last >= 1) root._fallbackActive = last;
        root._available = false; root._raw.data = {};
        root._lastTagsSig = root._lastTitlesSig = "";
        root._tagsRev++; root._titlesRev++;
        root._focusedMonitor = root._keyboardLayout = root._lastLine = "";
        if (!watcher.began) {
            if (!root._warnedStop) {
                console.warn("[MangoService] `mmsg` binary not found; using fallback tags");
                root._warnedStop = true;
            }
            return;
        }
        watcher.began = false;
        if (!root._warnedStop) {
            const hint = Quickshell.env("MANGO_INSTANCE_SIGNATURE") ? "" : " (MANGO_INSTANCE_SIGNATURE is unset)";
            console.warn("[MangoService] `mmsg watch all-monitors` stopped" + hint
                         + "; using fallback tags, retrying with backoff");
            root._warnedStop = true;
        }
        restartTimer.interval = root._backoff; restartTimer.restart();
        root._backoff = Math.min(30000, root._backoff * 2);
    }

    Process {
        id: watcher
        property bool began: false
        command: ["mmsg", "watch", "all-monitors"]
        running: true
        stdout: SplitParser { splitMarker: "\n"; onRead: data => root._handleLine(data) }
        onStarted: watcher.began = true
        onRunningChanged: if (!watcher.running) root._onWatcherStopped()
    }

    Timer { id: restartTimer; onTriggered: if (!watcher.running) watcher.running = true }
}
