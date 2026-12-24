pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "ConfigDefaults.js" as Defaults

// Customizable Wayfire shell keybinds synced to ~/.config/wayfire/wayfire.ini
// and persisted in config.json (automatically included in `abricos-wayfire export` / `import`).
Singleton {
    id: root

    readonly property var actions: [
        { id: "start",         label: "Start Menu",          cmd: "abricos-wayfire ipc call bar toggleMenu start",         defaultBind: "SUPER+Super_L" },
        { id: "launcher",      label: "App Launcher",        cmd: "abricos-wayfire ipc call bar toggleMenu launcher",      defaultBind: "SUPER+d" },
        { id: "quickSettings", label: "Quick Settings",      cmd: "abricos-wayfire ipc call bar toggleMenu quickSettings", defaultBind: "SUPER+a" },
        { id: "audioControl",  label: "Audio Control",       cmd: "abricos-wayfire ipc call bar toggleAudio",              defaultBind: "SUPER+CTRL+v" },
        { id: "settings",      label: "Bar Settings",        cmd: "abricos-wayfire ipc call bar toggleMenu settings",      defaultBind: "SUPER+Escape" },
        { id: "clipboard",     label: "Clipboard History",   cmd: "abricos-wayfire ipc call bar toggleMenu clipboard",     defaultBind: "SUPER+v" },
        { id: "notifications", label: "Notifications",       cmd: "abricos-wayfire ipc call bar toggleMenu notifications", defaultBind: "SUPER+h" },
        { id: "power",         label: "Power Overlay",       cmd: "abricos-wayfire ipc call bar togglePower",              defaultBind: "SUPER+p" },
        { id: "screenshot",    label: "Region Screenshot",   cmd: "abricos-wayfire screenshot",                            defaultBind: "SUPER+SHIFT+s" },
        { id: "app1",          label: "App 1",               cmd: "abricos-wayfire ipc call bar launchApp 1",              defaultBind: "SUPER+1" },
        { id: "app2",          label: "App 2",               cmd: "abricos-wayfire ipc call bar launchApp 2",              defaultBind: "SUPER+2" },
        { id: "app3",          label: "App 3",               cmd: "abricos-wayfire ipc call bar launchApp 3",              defaultBind: "SUPER+3" },
        { id: "app4",          label: "App 4",               cmd: "abricos-wayfire ipc call bar launchApp 4",              defaultBind: "SUPER+4" },
        { id: "app5",          label: "App 5",               cmd: "abricos-wayfire ipc call bar launchApp 5",              defaultBind: "SUPER+5" },
        { id: "app6",          label: "App 6",               cmd: "abricos-wayfire ipc call bar launchApp 6",              defaultBind: "SUPER+6" },
        { id: "app7",          label: "App 7",               cmd: "abricos-wayfire ipc call bar launchApp 7",              defaultBind: "SUPER+7" },
        { id: "app8",          label: "App 8",               cmd: "abricos-wayfire ipc call bar launchApp 8",              defaultBind: "SUPER+8" },
        { id: "app9",          label: "App 9",               cmd: "abricos-wayfire ipc call bar launchApp 9",              defaultBind: "SUPER+9" },
        { id: "appNew1",       label: "App 1 (New Window)",  cmd: "abricos-wayfire ipc call bar launchAppNew 1",           defaultBind: "SUPER+SHIFT+1" },
        { id: "appNew2",       label: "App 2 (New Window)",  cmd: "abricos-wayfire ipc call bar launchAppNew 2",           defaultBind: "SUPER+SHIFT+2" },
        { id: "appNew3",       label: "App 3 (New Window)",  cmd: "abricos-wayfire ipc call bar launchAppNew 3",           defaultBind: "SUPER+SHIFT+3" },
        { id: "appNew4",       label: "App 4 (New Window)",  cmd: "abricos-wayfire ipc call bar launchAppNew 4",           defaultBind: "SUPER+SHIFT+4" },
        { id: "appNew5",       label: "App 5 (New Window)",  cmd: "abricos-wayfire ipc call bar launchAppNew 5",           defaultBind: "SUPER+SHIFT+5" },
        { id: "appNew6",       label: "App 6 (New Window)",  cmd: "abricos-wayfire ipc call bar launchAppNew 6",           defaultBind: "SUPER+SHIFT+6" },
        { id: "appNew7",       label: "App 7 (New Window)",  cmd: "abricos-wayfire ipc call bar launchAppNew 7",           defaultBind: "SUPER+SHIFT+7" },
        { id: "appNew8",       label: "App 8 (New Window)",  cmd: "abricos-wayfire ipc call bar launchAppNew 8",           defaultBind: "SUPER+SHIFT+8" },
        { id: "appNew9",       label: "App 9 (New Window)",  cmd: "abricos-wayfire ipc call bar launchAppNew 9",           defaultBind: "SUPER+SHIFT+9" }
    ]

    readonly property var o: ConfigService.options
    readonly property string scriptPath: Quickshell.shellPath("scripts/sync-wayfire-keybinds.sh")
    readonly property var _bindsRef: o.keybinds
    readonly property string syncKey: JSON.stringify(root._buildEntries())
    readonly property bool hasCustom: {
        void root._bindsRef;
        for (let i = 0; i < root.actions.length; i++) {
            const a = root.actions[i];
            if (root.currentBind(a.id) !== a.defaultBind)
                return true;
        }
        return false;
    }

    property bool capturing: false
    property string lastError: ""

    property bool _ready: false
    property string _lastApplied: ""
    property string _pendingKey: ""
    property bool _rerun: false

    readonly property var _modOrder: ["SUPER", "CTRL", "ALT", "SHIFT"]
    readonly property var _modAliases: ({
        SUPER: "SUPER", META: "SUPER", WIN: "SUPER", LOGO: "SUPER", MOD4: "SUPER",
        CTRL: "CTRL", CONTROL: "CTRL",
        ALT: "ALT", MOD1: "ALT",
        SHIFT: "SHIFT"
    })
    readonly property var _modKeys: ({
        Super_L: "SUPER", Super_R: "SUPER",
        Control_L: "CTRL", Control_R: "CTRL",
        Alt_L: "ALT", Alt_R: "ALT",
        Shift_L: "SHIFT", Shift_R: "SHIFT"
    })
    readonly property var _prettyKey: ({
        Escape: "Esc", Return: "Enter", BackSpace: "Backspace",
        Prior: "PgUp", Next: "PgDn",
        Up: "↑", Down: "↓", Left: "←", Right: "→",
        minus: "-", equal: "=", bracketleft: "[", bracketright: "]",
        semicolon: ";", apostrophe: "'", comma: ",", period: ".",
        slash: "/", grave: "`", backslash: "\\"
    })

    function _actionById(id) {
        return root.actions.find(a => a.id === id) ?? null;
    }

    function currentBind(id) {
        const kb = root._bindsRef;
        if (kb && typeof kb === "object" && Object.prototype.hasOwnProperty.call(kb, id)) {
            const v = kb[id];
            if (v !== undefined && v !== null)
                return String(v).trim();
        }
        const act = root._actionById(id);
        return act ? act.defaultBind : (Defaults.values.keybinds[id] ?? "");
    }

    function normalizeCombo(raw) {
        const s = String(raw ?? "").trim();
        if (s === "") return "";
        const parts = s.split("+").map(p => p.trim()).filter(p => p !== "");
        if (parts.length === 0) return "";
        const mods = {};
        let key = "";
        for (let i = 0; i < parts.length; i++) {
            const tok = parts[i];
            const up = tok.toUpperCase();
            if (i < parts.length - 1) {
                if (up === "NONE") continue;
                const mapped = root._modAliases[up];
                if (!mapped) return null;
                mods[mapped] = true;
            } else {
                if (up === "NONE") return null;
                if (tok.length === 1 && /^[A-Za-z]$/.test(tok)) {
                    key = tok.toLowerCase();
                } else if (up === "ESC") {
                    key = "Escape";
                } else if (up === "ENTER") {
                    key = "Return";
                } else if (up === "BACKSPACE") {
                    key = "BackSpace";
                } else if (up === "SPACE") {
                    key = "space";
                } else if (up === "TAB") {
                    key = "Tab";
                } else if (up === "SUPER" || up === "META" || up === "WIN") {
                    key = "Super_L";
                    mods.SUPER = true;
                } else if (/^(?:[A-Za-z0-9_]+|KEY_[A-Z0-9_]+)$/.test(tok)) {
                    key = tok;
                } else {
                    return null;
                }
            }
        }
        if (key === "") return null;
        const modList = root._modOrder.filter(m => mods[m]);
        return modList.length > 0 ? (modList.join("+") + "+" + key) : key;
    }

    function formatCombo(combo) {
        const norm = root.normalizeCombo(combo);
        if (norm === null) return String(combo ?? "");
        if (norm === "") return "Unbound";
        if (norm === "SUPER+Super_L" || norm === "SUPER+Super_R" || norm === "Super_L")
            return "Super (tap)";
        const parts = norm.split("+");
        const key = parts.pop();
        const modLabels = parts.map(m => m.charAt(0) + m.slice(1).toLowerCase());
        let keyLabel = root._prettyKey[key] ?? "";
        if (keyLabel === "") {
            if (key.length === 1 && /^[a-z]$/.test(key)) keyLabel = key.toUpperCase();
            else if (key === "space") keyLabel = "Space";
            else keyLabel = key;
        }
        return modLabels.concat([keyLabel]).join(" + ");
    }

    function comboFromKeyEvent(event) {
        if (!event) return "";
        const k = event.key;
        let mods = event.modifiers;
        let keyName = "";

        if (k === Qt.Key_Backtab) {
            keyName = "Tab";
            mods = mods | Qt.ShiftModifier;
        } else if (k >= Qt.Key_A && k <= Qt.Key_Z) {
            keyName = String.fromCharCode(97 + (k - Qt.Key_A));
        } else if (k >= Qt.Key_0 && k <= Qt.Key_9) {
            keyName = String.fromCharCode(48 + (k - Qt.Key_0));
        } else if (k >= Qt.Key_F1 && k <= Qt.Key_F12) {
            keyName = "F" + (k - Qt.Key_F1 + 1);
        } else {
            const map = {};
            map[Qt.Key_Escape] = "Escape";
            map[Qt.Key_Tab] = "Tab";
            map[Qt.Key_Space] = "space";
            map[Qt.Key_Return] = "Return";
            map[Qt.Key_Enter] = "Return";
            map[Qt.Key_Backspace] = "BackSpace";
            map[Qt.Key_Delete] = "Delete";
            map[Qt.Key_Insert] = "Insert";
            map[Qt.Key_Home] = "Home";
            map[Qt.Key_End] = "End";
            map[Qt.Key_PageUp] = "Prior";
            map[Qt.Key_PageDown] = "Next";
            map[Qt.Key_Left] = "Left";
            map[Qt.Key_Right] = "Right";
            map[Qt.Key_Up] = "Up";
            map[Qt.Key_Down] = "Down";
            map[Qt.Key_Print] = "Print";
            map[Qt.Key_Minus] = "minus";
            map[Qt.Key_Equal] = "equal";
            map[Qt.Key_BracketLeft] = "bracketleft";
            map[Qt.Key_BracketRight] = "bracketright";
            map[Qt.Key_Semicolon] = "semicolon";
            map[Qt.Key_Apostrophe] = "apostrophe";
            map[Qt.Key_Comma] = "comma";
            map[Qt.Key_Period] = "period";
            map[Qt.Key_Slash] = "slash";
            map[Qt.Key_QuoteLeft] = "grave";
            map[Qt.Key_Backslash] = "backslash";
            map[Qt.Key_Exclam] = "1";
            map[Qt.Key_At] = "2";
            map[Qt.Key_NumberSign] = "3";
            map[Qt.Key_Dollar] = "4";
            map[Qt.Key_Percent] = "5";
            map[Qt.Key_AsciiCircum] = "6";
            map[Qt.Key_Ampersand] = "7";
            map[Qt.Key_Asterisk] = "8";
            map[Qt.Key_ParenLeft] = "9";
            map[Qt.Key_ParenRight] = "0";
            keyName = map[k] ?? "";
        }
        if (keyName === "") return "";

        const m = [];
        if (mods & Qt.MetaModifier) m.push("SUPER");
        if (mods & Qt.ControlModifier) m.push("CTRL");
        if (mods & Qt.AltModifier) m.push("ALT");
        if (mods & Qt.ShiftModifier) m.push("SHIFT");
        return m.length > 0 ? (m.join("+") + "+" + keyName) : keyName;
    }

    function _setError(msg) {
        root.lastError = String(msg ?? "");
        if (root.lastError !== "") errorTimer.restart();
        else errorTimer.stop();
    }

    function _commitMap(next) {
        ConfigService.set("keybinds", next);
        ConfigService.saveNow();
        debounce.restart();
    }

    function setBind(id, rawCombo) {
        const act = root._actionById(id);
        if (!act) return false;
        const norm = root.normalizeCombo(rawCombo);
        if (norm === null) {
            root._setError("Invalid shortcut format (use e.g. SUPER+SHIFT+s)");
            return false;
        }
        if (norm !== "") {
            for (let i = 0; i < root.actions.length; i++) {
                const other = root.actions[i];
                if (other.id === id) continue;
                const otherNorm = root.normalizeCombo(root.currentBind(other.id));
                if (otherNorm !== "" && otherNorm === norm) {
                    root._setError("Already bound to " + other.label);
                    return false;
                }
            }
        }
        root._setError("");
        const next = {};
        for (let i = 0; i < root.actions.length; i++) {
            const a = root.actions[i];
            next[a.id] = a.id === id ? norm : root.currentBind(a.id);
        }
        root._commitMap(next);
        return true;
    }

    function resetBind(id) {
        const act = root._actionById(id);
        if (!act) return;
        root.setBind(id, act.defaultBind);
    }

    function resetAll() {
        root._setError("");
        root._commitMap(Defaults.clone(Defaults.values.keybinds));
    }

    function _buildEntries() {
        const out = [];
        for (let i = 0; i < root.actions.length; i++) {
            const a = root.actions[i];
            const norm = root.normalizeCombo(root.currentBind(a.id));
            if (!norm) continue;
            const parts = norm.split("+");
            const key = parts.pop();
            const mods = parts.length > 0 ? parts.join("+") : "NONE";
            const isModTap = (parts.length === 1 && root._modKeys[key] === parts[0])
                          || (parts.length === 0 && !!root._modKeys[key]);
            out.push({
                id: a.id,
                mode: isModTap ? "bindr" : "bind",
                mods: mods,
                key: key,
                cmd: a.cmd
            });
        }
        return out;
    }

    function _launch() {
        if (syncProc.running) { root._rerun = true; return; }
        const key = root.syncKey;
        if (key === root._lastApplied) return;
        root._pendingKey = key;
        syncProc.command = ["bash", root.scriptPath, key];
        syncProc.running = true;
    }

    Component.onCompleted: {
        root._ready = true;
        debounce.restart();
    }

    onSyncKeyChanged: if (root._ready) debounce.restart()

    Process {
        id: syncProc
        stderr: StdioCollector {
            onStreamFinished: {
                const err = String(this.text || "").trim();
                if (err !== "") {
                    console.warn("[KeybindService]", err);
                    root._setError(err);
                }
            }
        }
        onExited: exitCode => {
            syncProc.command = [];
            if (exitCode === 0) root._lastApplied = root._pendingKey;
            else console.warn("[KeybindService] sync-wayfire-keybinds.sh exited with code", exitCode);
            if (root._rerun) { root._rerun = false; debounce.restart(); }
        }
    }

    Timer { id: debounce; interval: 250; onTriggered: root._launch() }
    Timer { id: errorTimer; interval: 4000; onTriggered: root.lastError = "" }
}
