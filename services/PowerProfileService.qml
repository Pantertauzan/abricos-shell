pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Laptop power profiles via power-profiles-daemon (`powerprofilesctl`, `busctl` fallback).
// Never drives TLP (it caused hard reboots on an NVIDIA hybrid laptop). tlp-pd can stand in for PPD
// on D-Bus, so when `tlpctl` exists the service stays off instead of trying the other tools.
Singleton {
    id: root

    readonly property bool available: _profiles.length > 0
    readonly property string profile: _profile
    readonly property var profiles: _profiles
    readonly property string degraded: _degraded
    readonly property string backend: _ctl !== "" ? "PPD" : ""
    readonly property var shortLabels: ({
        "power-saver": "Saver",
        "balanced": "Balanced",
        "performance": "Performance"
    })

    readonly property var _order: ["power-saver", "balanced", "performance"]
    property var _profiles: []
    property string _profile: ""
    property string _degraded: ""
    property string _ctl: ""
    property bool _missing: false
    property int _menuOpenCount: 0

    function setMenuOpen(open) {
        const prev = root._menuOpenCount;
        root._menuOpenCount = Math.max(0, prev + (open ? 1 : -1));
        if (prev === 0 && root._menuOpenCount > 0)
            root.refresh();
    }

    function set(id) {
        if (root._ctl === "" || root._profiles.indexOf(id) < 0 || id === root._profile)
            return;
        root._profile = id;
        if (root._ctl === "busctl") {
            Quickshell.execDetached([
                "busctl", "--system", "set-property",
                "org.freedesktop.UPower.PowerProfiles",
                "/org/freedesktop/UPower/PowerProfiles",
                "org.freedesktop.UPower.PowerProfiles",
                "ActiveProfile", "s", id
            ]);
        } else {
            Quickshell.execDetached([root._ctl, "set", id]);
        }
        settle.restart();
    }

    function cycle() {
        const n = root._profiles.length;
        if (n > 0)
            root.set(root._profiles[(root._profiles.indexOf(root._profile) + 1) % n]);
    }

    function refresh() {
        if (!root._missing && !listProc.running) {
            listProc.outText = null;
            listProc.exited = false;
            listProc.code = 0;
            listProc.running = true;
        }
    }

    function _finishList() {
        if (!listProc.exited || listProc.outText === null) return;
        const code = listProc.code, text = listProc.outText;
        listProc.exited = false; listProc.outText = null;
        if (code !== 0) {
            root._ctl = ""; root._profiles = []; root._profile = ""; root._degraded = "";
            return;
        }
        root._parse(text);
    }

    function _parse(text) {
        const lines = String(text ?? "").split("\n");
        const found = [];
        let active = "", degraded = "", current = "";
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            if (line === "MISSING") {
                root._missing = true;
                root._ctl = ""; root._profiles = []; root._profile = ""; root._degraded = "";
                return;
            }
            if (line.startsWith("BACKEND=")) {
                root._ctl = line.slice(8).trim();
                continue;
            }
            const head = /^\s*(\*)?\s*(power-saver|balanced|performance)\b:?/i.exec(line);
            if (head) {
                current = head[2].toLowerCase();
                if (found.indexOf(current) < 0) found.push(current);
                if (head[1] === "*") active = current;
                continue;
            }
            const deg = /^\s*Degraded:\s*(.+)$/i.exec(line);
            if (deg && current === "performance") {
                const raw = deg[1].trim();
                if (raw !== "" && !/^(no|none)$/i.test(raw)) {
                    const yesM = /^yes\s*\(?([^)]*)\)?$/i.exec(raw);
                    degraded = yesM ? (yesM[1].trim() || "yes") : raw;
                }
            }
        }
        const next = root._order.filter(p => found.indexOf(p) >= 0);
        if (next.join(",") !== root._profiles.join(",")) root._profiles = next;
        if (active !== "" && !settle.running) root._profile = active;
        root._degraded = degraded;
    }

    Process {
        id: listProc
        property var outText: null
        property bool exited: false
        property int code: 0
        command: ["sh", "-c",
            "if command -v tlpctl >/dev/null 2>&1; then " +
            "  echo MISSING; " +
            "elif command -v powerprofilesctl >/dev/null 2>&1 && out=$(powerprofilesctl list 2>/dev/null); then " +
            "  printf 'BACKEND=powerprofilesctl\\n%s\\n' \"$out\"; " +
            "elif command -v busctl >/dev/null 2>&1 && act=$(busctl --system get-property org.freedesktop.UPower.PowerProfiles /org/freedesktop/UPower/PowerProfiles org.freedesktop.UPower.PowerProfiles ActiveProfile 2>/dev/null); then " +
            "  act=${act#s \\\"}; act=${act%\\\"}; " +
            "  profs=$(busctl --system get-property org.freedesktop.UPower.PowerProfiles /org/freedesktop/UPower/PowerProfiles org.freedesktop.UPower.PowerProfiles Profiles 2>/dev/null || true); " +
            "  deg=$(busctl --system get-property org.freedesktop.UPower.PowerProfiles /org/freedesktop/UPower/PowerProfiles org.freedesktop.UPower.PowerProfiles PerformanceDegraded 2>/dev/null || true); " +
            "  deg=${deg#s \\\"}; deg=${deg%\\\"}; " +
            "  printf 'BACKEND=busctl\\n'; " +
            "  for p in power-saver balanced performance; do case \"$profs\" in *\"\\\"$p\\\"\"*) " +
            "    if [ \"$p\" = \"$act\" ]; then printf '* %s:\\n' \"$p\"; else printf '  %s:\\n' \"$p\"; fi; " +
            "    if [ \"$p\" = performance ] && [ -n \"$deg\" ]; then printf '    Degraded: %s\\n' \"$deg\"; fi; " +
            "  ;; esac; done; " +
            "elif ! command -v powerprofilesctl >/dev/null 2>&1 && ! command -v busctl >/dev/null 2>&1; then " +
            "  echo MISSING; " +
            "else exit 1; fi"]
        environment: ({ LC_ALL: "C" })
        stdout: StdioCollector { onStreamFinished: { listProc.outText = this.text; root._finishList(); } }
        onExited: exitCode => { listProc.code = exitCode; listProc.exited = true; root._finishList(); }
    }

    Timer { id: settle; interval: 700; onTriggered: root.refresh() }

    Component.onCompleted: root.refresh()

    Timer {
        interval: 15000
        repeat: true
        running: root._menuOpenCount > 0 && root.available && !root._missing
        onTriggered: root.refresh()
    }
}
