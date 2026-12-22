pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// RAM-only clipboard history (text + images) backed by wl-clipboard (`wl-paste` / `wl-copy`).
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
        Quickshell.execDetached(["sh", "-c", "wl-copy --type \"$1\" < \"$2\"", "_", item.mime, item.path]);
    }

    function remove(item) {
        if (!item?.path) return;
        root._entries = root._entries.filter(e => e.path !== item.path);
        root._unlink(item.path);
    }

    function clear() {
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
        if (!data?.path || !data?.hash || (data.kind !== "text" && data.kind !== "image"))
            return;
        if (data.kind === "text") {
            textWatch.retries = 0;
        } else {
            imagePngWatch.retries = 0;
            imageWatch.retries = 0;
        }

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
            if (!root._missing) {
                textWatch.running = true;
                imagePngWatch.running = true;
                imageWatch.running = true;
            }
        }
    }

    Process {
        id: textWatch
        property bool began: false
        property int retries: 0
        property real startedAt: 0
        command: ["wl-paste", "--type", "text", "--watch", "sh", root._hookScript, "text", root.ramDir]
        stdout: SplitParser { splitMarker: "\n"; onRead: line => root._onCaptured(line) }
        onStarted: { textWatch.began = true; textWatch.startedAt = Date.now(); }
        onRunningChanged: root._onWatchStopped(textWatch, textRestart)
    }

    Process {
        id: imagePngWatch
        property bool began: false
        property int retries: 0
        property real startedAt: 0
        command: ["wl-paste", "--type", "image/png", "--watch", "sh", root._hookScript, "image", root.ramDir]
        stdout: SplitParser { splitMarker: "\n"; onRead: line => root._onCaptured(line) }
        onStarted: { imagePngWatch.began = true; imagePngWatch.startedAt = Date.now(); }
        onRunningChanged: root._onWatchStopped(imagePngWatch, imagePngRestart)
    }

    Process {
        id: imageWatch
        property bool began: false
        property int retries: 0
        property real startedAt: 0
        command: ["wl-paste", "--type", "image", "--watch", "sh", root._hookScript, "image-fallback", root.ramDir]
        stdout: SplitParser { splitMarker: "\n"; onRead: line => root._onCaptured(line) }
        onStarted: { imageWatch.began = true; imageWatch.startedAt = Date.now(); }
        onRunningChanged: root._onWatchStopped(imageWatch, imageRestart)
    }

    Timer { id: textRestart; interval: 3000; onTriggered: if (root._ready && !root._missing && !textWatch.running) textWatch.running = true }
    Timer { id: imagePngRestart; interval: 3000; onTriggered: if (root._ready && !root._missing && !imagePngWatch.running) imagePngWatch.running = true }
    Timer { id: imageRestart; interval: 3000; onTriggered: if (root._ready && !root._missing && !imageWatch.running) imageWatch.running = true }

    Component.onDestruction: Quickshell.execDetached(["rm", "-rf", "--", root.ramDir])
}
