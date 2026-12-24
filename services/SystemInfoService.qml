pragma Singleton

import Quickshell
import Quickshell.Io

// Fastfetch-style host info for Start Menu (OS, kernel, WM, packages, uptime).
Singleton {
    id: root

    readonly property string userHost: _userHost
    readonly property string os: _os
    readonly property string kernel: _kernel
    readonly property string wm: _wm
    readonly property string packages: _packages
    readonly property string uptime: _uptime

    property string _userHost: ""
    property string _os: "Linux"
    property string _kernel: ""
    property string _wm: "Wayfire"
    property string _packages: ""
    property string _uptime: ""
    property bool _staticLoaded: false
    property bool _uptimeReady: false

    function refresh() {
        if (!root._staticLoaded && !staticProc.running)
            staticProc.running = true;
        if (!root._uptimeReady) root._uptimeReady = true;
        else uptimeFile.reload();
    }

    function _parseStatic(text) {
        let parsedAny = false;
        for (const raw of String(text ?? "").split("\n")) {
            const idx = raw.indexOf("=");
            if (idx <= 0) continue;
            const k = raw.slice(0, idx).trim();
            const v = raw.slice(idx + 1).trim();
            if (k === "USERHOST" && v !== "") { root._userHost = v; parsedAny = true; }
            else if (k === "OS" && v !== "") root._os = v;
            else if (k === "KERNEL" && v !== "") { root._kernel = v; parsedAny = true; }
            else if (k === "WM" && v !== "") root._wm = v;
            else if (k === "PKGS" && v !== "") root._packages = v;
        }
        if (parsedAny) root._staticLoaded = true;
    }

    function _parseUptime(text) {
        const secs = Math.floor(parseFloat(String(text ?? "").trim().split(/\s+/)[0]) || 0);
        if (secs <= 0) return;
        const d = Math.floor(secs / 86400);
        const h = Math.floor((secs % 86400) / 3600);
        const m = Math.floor((secs % 3600) / 60);
        const parts = [];
        if (d > 0) parts.push(d + "d");
        if (h > 0 || d > 0) parts.push(h + "h");
        parts.push(m + "m");
        root._uptime = parts.join(" ");
    }

    FileView {
        id: uptimeFile
        path: root._uptimeReady ? "/proc/uptime" : ""
        printErrors: false
        onLoaded: root._parseUptime(uptimeFile.text())
    }

    Process {
        id: staticProc
        command: ["sh", "-c",
            "run_to() { if command -v timeout >/dev/null 2>&1; then timeout \"$@\"; else shift; \"$@\"; fi; }; " +
            "u=\"${USER:-$(id -un 2>/dev/null || echo user)}\"; " +
            "h=\"$(cat /etc/hostname 2>/dev/null || uname -n 2>/dev/null || echo linux)\"; " +
            "printf 'USERHOST=%s@%s\\n' \"$u\" \"$h\"; " +
            "os=\"$(. /etc/os-release 2>/dev/null && printf '%s' \"${PRETTY_NAME:-$NAME}\")\"; " +
            "printf 'OS=%s\\n' \"${os:-Linux}\"; " +
            "printf 'KERNEL=%s\\n' \"$(uname -r 2>/dev/null || true)\"; " +
            "wm=\"${XDG_CURRENT_DESKTOP:-Wayfire}\"; " +
            "case \"$wm\" in *[Ww][Aa][Yy][Ff][Ii][Rr][Ee]*|'') wm='Wayfire';; esac; " +
            "if command -v wayfire >/dev/null 2>&1; then " +
            "  v=\"$(run_to 1 wayfire --version 2>/dev/null | head -n1 | grep -oE '[0-9]+\\.[0-9]+(\\.[0-9]+)?' | head -n1)\"; " +
            "  [ -n \"$v\" ] && wm=\"Wayfire $v\"; " +
            "fi; " +
            "printf 'WM=%s\\n' \"$wm\"; " +
            "pkgs=''; " +
            "add_pkg() { [ \"${1:-0}\" -gt 0 ] 2>/dev/null && pkgs=\"${pkgs:+$pkgs, }$1 ($2)\"; }; " +
            "if command -v pacman >/dev/null 2>&1; then " +
            "  add_pkg \"$(pacman -Qq 2>/dev/null | wc -l)\" pacman; " +
            "elif command -v dpkg-query >/dev/null 2>&1; then " +
            "  add_pkg \"$(dpkg-query -f '.\\n' -W 2>/dev/null | wc -l)\" dpkg; " +
            "elif command -v rpm >/dev/null 2>&1; then " +
            "  add_pkg \"$(rpm -qa 2>/dev/null | wc -l)\" rpm; " +
            "fi; " +
            "if command -v flatpak >/dev/null 2>&1; then " +
            "  add_pkg \"$(run_to 2 flatpak list --app --columns=application 2>/dev/null | wc -l)\" flatpak; " +
            "fi; " +
            "if command -v snap >/dev/null 2>&1; then " +
            "  add_pkg \"$(run_to 2 snap list 2>/dev/null | awk 'NR>1{c++}END{print c+0}')\" snap; " +
            "fi; " +
            "if command -v brew >/dev/null 2>&1; then " +
            "  add_pkg \"$(run_to 2 brew list -1 2>/dev/null | wc -l)\" brew; " +
            "fi; " +
            "if command -v nix-store >/dev/null 2>&1; then " +
            "  add_pkg \"$(run_to 2 nix-store -q --requisites /run/current-system/sw \"$HOME/.nix-profile\" 2>/dev/null | sort -u | wc -l)\" nix; " +
            "fi; " +
            "[ -n \"$pkgs\" ] && printf 'PKGS=%s\\n' \"$pkgs\""
        ]
        stdout: StdioCollector { onStreamFinished: root._parseStatic(this.text) }
    }
}
