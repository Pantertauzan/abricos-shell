pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// RAM-only clipboard history (text + images) backed by a single wl-paste --watch process,
// with automatic empty-selection persistence when a source app closes.
Singleton {
    id: root

    readonly property int maxEntries: 30
    readonly property int maxTotalBytes: 67108864   // 64 MiB cap in tmpfs
    readonly property string ramDir: {
        const base = Quickshell.env("XDG_RUNTIME_DIR") || "/dev/shm";
        const u = (Quickshell.env("USER") || "user").replace(/[^a-zA-Z0-9_-]/g, "_");
        return base + "/abricos-clipboard-" + u + "-" + Quickshell.processId;
    }
    readonly property string _hookScript: Quickshell.shellPath("services/clipboard/capture.sh")

    readonly property int count: _entries.length
    readonly property int totalBytes: {
        let sum = 0;
        for (const e of _entries) sum += e.bytes;
        return sum;
    }
    readonly property bool available: !_missing

    property var _entries: []
    property bool _missing: false
    property bool _warned: false
    property bool _ready: false
    property bool _lastWasSensitive: false
    property real _lastPersistAt: 0
    property real _suppressPersistUntil: 0

    function search(query, filter) {
        const q = String(query ?? "").trim().toLowerCase();
        const kind = String(filter ?? "all");
        const out = [];
        for (const e of root._entries) {
            if (kind !== "all" && e.kind !== kind) continue;
            if (q !== "") {
                const hay = e.kind === "text"
                    ? e.previewLower
                    : ("image " + e.mime + " " + root.formatBytes(e.bytes)).toLowerCase();
                if (hay.indexOf(q) < 0) continue;
            }
            out.push(e);
        }
        return out;
    }

    function copy(item) {
        if (!item?.path || !item?.mime) return;
        persistTimer.stop();
        root._lastWasSensitive = false;
        Quickshell.execDetached(["sh", "-c", "wl-copy --type \"$1\" < \"$2\" >/dev/null 2>&1", "_", item.mime, item.path]);
    }

    function remove(item) {
        if (!item?.path) return;
        persistTimer.stop();
        root._suppressPersistUntil = Date.now() + 2000;
        root._entries = root._entries.filter(e => e.path !== item.path);
        root._unlink(item.path);
    }

    function clear() {
        persistTimer.stop();
        root._suppressPersistUntil = Date.now() + 2000;
        const paths = root._entries.map(e => e.path).filter(p => p && p.startsWith(root.ramDir + "/"));
        root._entries = [];
        if (paths.length > 0)
            Quickshell.execDetached(["rm", "-f", "--"].concat(paths));
    }

    function formatBytes(b) {
        const n = Number(b) || 0;
        if (n < 1024) return n + " B";
        if (n < 1048576) return (n / 1024).toFixed(n < 10240 ? 1 : 0) + " KB";
        return (n / 1048576).toFixed(1) + " MB";
    }

    function _unlink(path) {
        if (path && path.startsWith(root.ramDir + "/"))
            Quickshell.execDetached(["rm", "-f", "--", path]);
    }

    function _onCaptured(line) {
        const s = String(line ?? "").trim();
        if (s === "") return;
        let data = null;
        try { data = JSON.parse(s); } catch (e) { return; }

        if (data?.kind === "sensitive") {
            persistTimer.stop();
            root._lastWasSensitive = true;
            return;
        }
        if (data?.kind === "cleared") {
            const now = Date.now();
            if (!root._lastWasSensitive
                    && root._entries.length > 0
                    && now >= root._suppressPersistUntil
                    && (now - root._lastPersistAt > 1500)) {
                persistTimer.targetPath = root._entries[0].path;
                persistTimer.targetMime = root._entries[0].mime;
                persistTimer.restart();
            }
            return;
        }
        if (!data?.path || !data?.hash || (data.kind !== "text" && data.kind !== "image"))
            return;

        persistTimer.stop();
        root._lastWasSensitive = false;
        clipWatch.retries = 0;

        const now = Date.now();
        const cur = root._entries;
        const dupIdx = cur.findIndex(e => e.hash === data.hash);

        if (dupIdx >= 0) {
            if (data.path !== cur[dupIdx].path) root._unlink(data.path);
            const bumped = Object.assign({}, cur[dupIdx], { time: now });
            const next = [bumped];
            for (let i = 0; i < cur.length; i++)
                if (i !== dupIdx) next.push(cur[i]);
            root._entries = next;
            return;
        }

        const preview = String(data.preview ?? "");
        const item = {
            kind: data.kind, mime: String(data.mime ?? ""),
            path: String(data.path), hash: String(data.hash),
            bytes: Number(data.bytes) || 0, lines: Number(data.lines) || 1,
            preview: preview, previewLower: preview.toLowerCase(), time: now
        };
        const next = [item].concat(cur);
        let total = 0;
        for (const e of next) total += e.bytes;
        while (next.length > root.maxEntries || (next.length > 1 && total > root.maxTotalBytes)) {
            const evicted = next.pop();
            total -= evicted.bytes;
            root._unlink(evicted.path);
        }
        root._entries = next;
    }

    function _onWatchStopped(proc, restartTimer) {
        if (proc.running) return;
        if (!proc.began) {
            root._missing = true;
            if (!root._warned) {
                console.warn("[ClipboardService] wl-paste not found (install wl-clipboard)");
                root._warned = true;
            }
        } else if (!root._missing && root._ready) {
            if (Date.now() - proc.startedAt > 15000) proc.retries = 0;
            if (proc.retries < 5) {
                restartTimer.interval = Math.min(60000, 3000 * Math.pow(2, proc.retries));
                proc.retries += 1;
                restartTimer.restart();
            }
        }
        proc.began = false;
    }

    // Re-publish the latest captured item only if the clipboard stays empty after a source app exits.
    Timer {
        id: persistTimer
        interval: 250
        property string targetPath: ""
        property string targetMime: ""
        onTriggered: {
            if (root._lastWasSensitive || targetPath === "" || targetMime === "")
                return;
            if (root._entries.length === 0 || root._entries[0].path !== targetPath)
                return;
            root._lastPersistAt = Date.now();
            Quickshell.execDetached([
                "sh", "-c",
                "[ -f \"$2\" ] && ! wl-paste --list-types 2>/dev/null | grep -q . && wl-copy --type \"$1\" < \"$2\" >/dev/null 2>&1 || true",
                "_", targetMime, targetPath
            ]);
        }
    }

    // Create private tmpfs dir and reap only stale dirs owned by this user whose PID exited.
    Process {
        id: initProc
        command: [
            "sh", "-c",
            "dir=\"$1\"; base=\"$(dirname \"$dir\")\"; "
            + "for d in \"$base\"/abricos-clipboard-*; do "
            + "[ -d \"$d\" ] && [ -O \"$d\" ] && [ \"$d\" != \"$dir\" ] || continue; "
            + "pid=\"${d##*-}\"; case \"$pid\" in ''|*[!0-9]*) rm -rf \"$d\" 2>/dev/null || true ;; "
            + "*) kill -0 \"$pid\" 2>/dev/null || rm -rf \"$d\" 2>/dev/null || true ;; esac; "
            + "done; mkdir -p -m 700 \"$dir\"",
            "_", root.ramDir
        ]
        running: true
        onExited: exitCode => {
            if (exitCode !== 0) {
                console.warn("[ClipboardService] failed to prepare tmpfs dir:", root.ramDir);
                return;
            }
            root._ready = true;
            if (!root._missing)
                clipWatch.running = true;
        }
    }

    // Single watcher prevents multi-client wlr_data_control contention on copy/paste.
    Process {
        id: clipWatch
        property bool began: false
        property int retries: 0
        property real startedAt: 0
        command: ["wl-paste", "--watch", "sh", root._hookScript, root.ramDir]
        stdout: SplitParser { splitMarker: "\n"; onRead: line => root._onCaptured(line) }
        onStarted: { clipWatch.began = true; clipWatch.startedAt = Date.now(); }
        onRunningChanged: root._onWatchStopped(clipWatch, clipRestart)
    }

    Timer {
        id: clipRestart
        interval: 3000
        onTriggered: if (root._ready && !root._missing && !clipWatch.running) clipWatch.running = true
    }

    Component.onDestruction: Quickshell.execDetached(["rm", "-rf", "--", root.ramDir])
}
