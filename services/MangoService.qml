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
    readonly property string layoutSymbol: _layoutSymbol
    readonly property string layoutMode: _layoutMode   // "stacking" | "tile" | ""
    readonly property bool isStacking: _layoutMode === "stacking"
    readonly property int tagsRev: _tagsRev
    readonly property int titlesRev: _titlesRev
    readonly property int layoutRev: _layoutRev

    property bool _available: false
    property bool _legacyMode: false
    property bool _gotJson: false
    readonly property var _raw: ({ data: ({}) })
    property int _tagsRev: 0
    property int _titlesRev: 0
    property int _layoutRev: 0
    property string _lastTagsSig: ""
    property string _lastTitlesSig: ""
    property string _lastLayoutSig: ""
    property string _focusedMonitor: ""
    property string _keyboardLayout: ""
    property string _layoutSymbol: ""
    property string _layoutMode: ""
    property int _fallbackActive: 1
    property string _lastLine: ""
    property int _backoff: 3000
    property bool _warnedStop: false
    property bool _warnedParse: false

    function _isStackingSymbol(sym) {
        const s = String(sym ?? "").trim().toUpperCase();
        return s === "ST" || s === "STACKING";
    }

    // Non-reactive lookup via constant holder so window title churn never rebuilds TagBar.
    function _monitorRaw(name) {
        const m = root._raw.data;
        if (name && Object.prototype.hasOwnProperty.call(m, name))
            return m[name];
        const keys = Object.keys(m);
        if (name) {
            const lower = String(name).toLowerCase();
            for (let i = 0; i < keys.length; i++)
                if (keys[i].toLowerCase() === lower) return m[keys[i]];
        }
        if (keys.length === 1)
            return m[keys[0]];
        return null;
    }

    function layoutSymbolForMonitor(screenName) {
        void root._layoutRev;
        return root._monitorRaw(screenName)?.layoutSymbol ?? root._layoutSymbol;
    }

    function isStackingForMonitor(screenName) {
        void root._layoutRev;
        if (!root.available) return false;
        const mon = root._monitorRaw(screenName);
        if (!mon) return root.isStacking;
        return root._isStackingSymbol(mon.layoutSymbol);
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
        if (!mon) {
            root._fallbackActive = n;
            root._tagsRev++;
        }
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
        if (root.available) {
            Quickshell.execDetached(root._legacyMode ? ["mmsg", "-d", cmd] : ["mmsg", "dispatch", cmd]);
        } else {
            console.info("[MangoService] dry-run (mmsg unavailable): mmsg dispatch", cmd);
        }
    }

    function _escapeRegex(s) { return String(s).replace(/[.*+?^${}()|[\]\\]/g, "\\$&"); }
    function _warnParse(msg) { if (!root._warnedParse) console.warn("[MangoService]", msg); root._warnedParse = true; }

    function _handleLine(line) {
        const s = String(line ?? "").trim();
        if (s === "") return;
        if (root._legacyMode) {
            root._handleLegacyLine(s);
            return;
        }
        if (s === root._lastLine) return;
        root._lastLine = s;
        let data = null;
        try { data = JSON.parse(s); }
        catch (e) { root._warnParse("unparsable mmsg line: " + s.slice(0, 120)); return; }
        if (data?.error !== undefined) root._warnParse("mmsg error: " + data.error);
        else if (Array.isArray(data?.monitors)) { root._gotJson = true; root._applySnapshot(data.monitors); }
        else if (Array.isArray(data)) { root._gotJson = true; root._applySnapshot(data); }
    }

    // Legacy pre-JSON `mmsg -w` line format:
    //   <mon> tag <idx> <state: 0=none,1=active,2=urgent> <clients> <focused>
    //   <mon> selmon <0|1>
    //   <mon> title <window title>
    //   <mon> kb_layout <layout>
    //   <mon> layout <symbol>
    function _handleLegacyLine(s) {
        const sp1 = s.indexOf(" ");
        if (sp1 <= 0) return;
        const monName = s.slice(0, sp1);
        const rest = s.slice(sp1 + 1).trim();
        const sp2 = rest.indexOf(" ");
        const kind = sp2 > 0 ? rest.slice(0, sp2) : rest;
        const payload = sp2 > 0 ? rest.slice(sp2 + 1) : "";

        const map = root._raw.data;
        if (!Object.prototype.hasOwnProperty.call(map, monName)) {
            map[monName] = {
                name: monName, active: false, tagNum: 9, activeTags: [],
                tagsByIndex: {}, title: "", appId: "", keyboardLayout: "", layoutSymbol: ""
            };
        }
        const mon = map[monName];
        root._available = true;
        root._backoff = 3000;
        root._warnedStop = false;

        if (kind === "tag") {
            const parts = payload.trim().split(/\s+/);
            const idx = Number(parts[0] ?? 0);
            const st = Number(parts[1] ?? 0);
            const clients = Math.max(0, Number(parts[2] ?? 0) || 0);
            if (idx >= 1 && idx <= 9) {
                const active = (st === 1);
                const urgent = (st === 2);
                mon.tagsByIndex[idx] = { index: idx, active: active, urgent: urgent, clients: clients };
                if (idx > mon.tagNum) mon.tagNum = idx;
                const activeList = [];
                for (let i = 1; i <= mon.tagNum; i++)
                    if (mon.tagsByIndex[i]?.active) activeList.push(i);
                mon.activeTags = activeList;
                root._tagsRev++;
            }
        } else if (kind === "selmon") {
            const isActive = payload.trim() === "1";
            mon.active = isActive;
            if (isActive) {
                root._focusedMonitor = monName;
                if (mon.layoutSymbol !== "") {
                    root._layoutSymbol = mon.layoutSymbol;
                    root._layoutMode = root._isStackingSymbol(mon.layoutSymbol) ? "stacking" : "tile";
                    root._layoutRev++;
                }
            }
        } else if (kind === "layout") {
            const sym = payload.trim();
            if (mon.layoutSymbol !== sym) {
                mon.layoutSymbol = sym;
                if (monName === root._focusedMonitor || root._focusedMonitor === "") {
                    root._layoutSymbol = sym;
                    root._layoutMode = sym !== "" ? (root._isStackingSymbol(sym) ? "stacking" : "tile") : "";
                }
                root._layoutRev++;
            }
        } else if (kind === "title") {
            if (mon.title !== payload) {
                mon.title = payload;
                root._titlesRev++;
            }
        } else if (kind === "kb_layout") {
            mon.keyboardLayout = payload.trim();
            if (monName === root._focusedMonitor || root._focusedMonitor === "")
                root._keyboardLayout = mon.keyboardLayout;
        }
        if (root._focusedMonitor === "")
            root._focusedMonitor = monName;
    }

    function _applySnapshot(list) {
        const map = {};
        let focused = "", tagsSig = "", titlesSig = "", layoutSig = "";
        for (const m of list) {
            if (typeof m?.name !== "string" || m.name === "") continue;
            const rawTags = Array.isArray(m.tags) ? m.tags : [], tagsByIndex = {};
            const tagNum = Number(m.tag_num ?? rawTags.length) || rawTags.length;
            const activeTags = Array.isArray(m.active_tags) ? m.active_tags.map(Number) : [];
            tagsSig += m.name + ":" + tagNum + ":" + activeTags.join(",") + "|";
            let activeTagLayout = "";
            for (const t of rawTags) {
                const idx = Number(t?.index ?? 0);
                if (idx > 0) {
                    const a = !!t?.is_active, u = !!t?.is_urgent, c = Math.max(0, Number(t?.client_count ?? 0) || 0);
                    tagsByIndex[idx] = { index: idx, active: a, urgent: u, clients: c };
                    tagsSig += idx + (a ? "A" : "") + (u ? "U" : "") + ":" + c + ";";
                    if (a && activeTagLayout === "" && typeof t?.layout === "string")
                        activeTagLayout = t.layout.trim();
                }
            }
            const layoutSym = String(m.layout_symbol ?? m.layout ?? activeTagLayout ?? "").trim();
            layoutSig += m.name + ":" + layoutSym + "|";
            const client = m.active_client ?? {};
            const title = String(client.title ?? ""), appId = String(client.appid ?? "");
            titlesSig += m.name + "\u0001" + title + "\u0001" + appId + "\u0002";
            map[m.name] = {
                name: m.name, active: !!m.active, tagNum: tagNum, activeTags: activeTags,
                tagsByIndex: tagsByIndex, title: title, appId: appId,
                keyboardLayout: String(m.keyboardlayout ?? ""),
                layoutSymbol: layoutSym
            };
            if (m.active && focused === "") focused = m.name;
        }
        const names = Object.keys(map);
        if (focused === "")
            focused = names.indexOf(root._focusedMonitor) >= 0 ? root._focusedMonitor : (names[0] ?? "");
        const focusedLayout = map[focused]?.layoutSymbol ?? "";
        root._raw.data = map;
        root._focusedMonitor = focused;
        root._keyboardLayout = map[focused]?.keyboardLayout ?? "";
        root._layoutSymbol = focusedLayout;
        root._layoutMode = focusedLayout !== "" ? (root._isStackingSymbol(focusedLayout) ? "stacking" : "tile") : "";
        root._backoff = 3000; root._warnedStop = false; root._available = true;
        if (tagsSig !== root._lastTagsSig) { root._lastTagsSig = tagsSig; root._tagsRev++; }
        if (titlesSig !== root._lastTitlesSig) { root._lastTitlesSig = titlesSig; root._titlesRev++; }
        if (layoutSig !== root._lastLayoutSig) { root._lastLayoutSig = layoutSig; root._layoutRev++; }
    }

    function _onWatcherStopped() {
        const last = Number(root._monitorRaw(root._focusedMonitor)?.activeTags?.[0] ?? 0);
        if (last >= 1) root._fallbackActive = last;

        // If `mmsg watch all-monitors` exited before producing any JSON, try legacy `mmsg -w`.
        if (watcher.began && !root._legacyMode && !root._gotJson) {
            watcher.began = false;
            root._legacyMode = true;
            root._raw.data = {};
            root._lastLine = "";
            watcher.command = ["mmsg", "-w"];
            watcher.running = true;
            return;
        }

        root._available = false; root._raw.data = {};
        root._lastTagsSig = root._lastTitlesSig = root._lastLayoutSig = "";
        root._tagsRev++; root._titlesRev++; root._layoutRev++;
        root._focusedMonitor = root._keyboardLayout = root._layoutSymbol = root._layoutMode = root._lastLine = "";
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
            console.warn("[MangoService] `mmsg` watcher stopped" + hint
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
