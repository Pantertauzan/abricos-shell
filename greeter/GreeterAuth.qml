pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd
import "."

// Greetd PAM authentication, session/user discovery, pre-launch unblur handoff,
// and system power actions. Safely falls back to preview mode when GREETD_SOCK is absent.
Singleton {
    id: root

    readonly property bool greetdAvailable: Greetd.available
    readonly property bool busy: _busy
    readonly property bool authenticated: _authenticated
    readonly property bool exiting: _exiting
    readonly property bool echoPrompt: _echoPrompt
    readonly property string promptLabel: _promptLabel
    readonly property string statusMessage: _statusMessage
    readonly property bool statusIsError: _statusIsError
    readonly property var sessions: _sessions
    readonly property var users: _users
    property int sessionIndex: 0
    property string username: ""

    readonly property var currentSession: (_sessions.length > 0 && sessionIndex >= 0 && sessionIndex < _sessions.length)
        ? _sessions[sessionIndex]
        : (_sessions.length > 0
            ? _sessions[0]
            : ({ id: "", name: "Default Session", exec: "", type: "wayland", desktop: "", desktopNames: "" }))

    readonly property var currentUserObj: {
        const u = String(root.username || "").trim();
        if (u === "" || !Array.isArray(root._users)) return null;
        return root._users.find(item => item && item.username === u) ?? null;
    }
    readonly property string displayName: (root.currentUserObj && root.currentUserObj.display)
        ? String(root.currentUserObj.display) : (root.username || "User")
    readonly property string userAvatarUrl: {
        const a = (root.currentUserObj && root.currentUserObj.avatar) ? String(root.currentUserObj.avatar).trim() : "";
        if (a !== "") return GreeterTheme._fileUrl(a);
        return GreeterTheme.avatarUrl;
    }

    property bool _busy: false
    property bool _authenticated: false
    property bool _exiting: false
    property bool _awaitingPrompt: false
    property bool _echoPrompt: false
    property bool _hasPendingSecret: false
    property bool _cancelling: false
    property string _queuedUser: ""
    property string _promptLabel: "Password"
    property string _statusMessage: ""
    property bool _statusIsError: false
    property string _pendingSecret: ""
    property var _sessions: []
    property var _users: []

    signal clearPassword()

    function selectSession(idx) { if (idx >= 0 && idx < root._sessions.length) root.sessionIndex = idx; }

    function submit(userInput, secretInput) {
        if (root._authenticated || root._busy) return;
        const u = String(userInput ?? "").trim();
        const secret = String(secretInput ?? "");
        if (u === "") { root._setStatus("Enter a username", true); return; }
        root.username = u; root._setStatus("", false);
        if (!Greetd.available) {
            root._busy = true; root._authenticated = true;
            root._setStatus("Preview login — signing in…", false);
            previewResetTimer.restart();
            return;
        }
        if (root._awaitingPrompt && Greetd.state === GreetdState.Authenticating && Greetd.user === u) {
            root._busy = true; root._awaitingPrompt = false;
            Greetd.respond(secret);
            return;
        }
        root._busy = true; root._awaitingPrompt = false; root._echoPrompt = false;
        root._promptLabel = "Password"; root._pendingSecret = secret; root._hasPendingSecret = true;
        if (Greetd.state !== GreetdState.Inactive) {
            root._cancelling = true; root._queuedUser = u;
            Greetd.cancelSession();
            if (Greetd.state !== GreetdState.Inactive) { cancelFallback.restart(); return; }
            root._cancelling = false; root._queuedUser = "";
        }
        Greetd.createSession(u);
    }

    function _finishCancel() {
        cancelFallback.stop();
        if (!root._cancelling) return;
        root._cancelling = false;
        const u = root._queuedUser; root._queuedUser = "";
        if (u !== "") Greetd.createSession(u);
    }

    function runPower(action) {
        const cmds = { suspend: ["systemctl", "suspend"], reboot: ["systemctl", "reboot"], poweroff: ["systemctl", "poweroff"] };
        if (!cmds[action]) return;
        if (!Greetd.available) { root._setStatus("Preview mode: would run systemctl " + action, false); return; }
        Quickshell.execDetached(cmds[action]);
    }

    function _setStatus(msg, isErr) { root._statusMessage = String(msg || "").trim(); root._statusIsError = !!isErr; }

    function _resetFailed(msg) {
        fadeTimer.stop(); launchTimer.stop();
        root._busy = false; root._awaitingPrompt = false; root._pendingSecret = "";
        root._hasPendingSecret = false; root._authenticated = false; root._exiting = false;
        root._setStatus(msg, true);
        root.clearPassword();
    }

    function _launchNow() {
        const s = root.currentSession;
        const desktop = String(s.desktop || s.id || "").trim();
        const env = ["XDG_SESSION_TYPE=wayland"];
        if (s.desktopNames || desktop !== "")
            env.push("XDG_CURRENT_DESKTOP=" + (s.desktopNames || desktop));
        if (desktop !== "")
            env.push("XDG_SESSION_DESKTOP=" + desktop);
        if (s.id || desktop !== "")
            env.push("DESKTOP_SESSION=" + (s.id || desktop));
        const execStr = String(s.exec || "").trim();
        const cmd = execStr !== ""
            ? [Quickshell.shellPath("launch-session.sh"), execStr]
            : [Quickshell.shellPath("launch-session.sh")];
        if (Greetd.state === GreetdState.ReadyToLaunch) Greetd.launch(cmd, env);
        else root._resetFailed("Session handoff interrupted — please sign in again");
    }

    function _applyEnv(text) {
        try {
            const data = JSON.parse(text);
            if (Array.isArray(data.sessions) && data.sessions.length > 0) {
                root._sessions = data.sessions;
                const want = String(GreeterTheme.defaultSession || "").trim().toLowerCase();
                const idx = want !== "" ? data.sessions.findIndex(s => {
                    if (!s) return false;
                    const sid = String(s.id || "").trim().toLowerCase();
                    const sname = String(s.name || "").trim().toLowerCase();
                    const sexec = String(s.exec || "").trim().toLowerCase();
                    const sexecBase = sexec.split(/\s+/)[0].split("/").pop();
                    return sid === want || sname === want || sexec === want || sexecBase === want;
                }) : -1;
                root.sessionIndex = idx >= 0 ? idx : 0;
            }
            if (Array.isArray(data.users) && data.users.length > 0) {
                root._users = data.users;
                if (root.username === "") {
                    const def = GreeterTheme.defaultUser;
                    root.username = (def !== "" && data.users.some(u => u.username === def)) ? def : data.users[0].username;
                }
            } else if (root.username === "" && GreeterTheme.defaultUser !== "") {
                root.username = GreeterTheme.defaultUser;
            }
            if (Greetd.available && typeof data.lastError === "string" && data.lastError.trim() !== "")
                root._setStatus(data.lastError, true);
        } catch (e) { console.warn("[GreeterAuth] session list error:", e); }
    }

    Component.onCompleted: {
        if (GreeterTheme.defaultUser !== "") root.username = GreeterTheme.defaultUser;
        envProc.command = ["bash", Quickshell.shellPath("list-env.sh")];
        envProc.running = true;
    }
    Component.onDestruction: { root._pendingSecret = ""; root._hasPendingSecret = false; }

    Connections {
        target: Greetd
        function onStateChanged() { if (root._cancelling && Greetd.state === GreetdState.Inactive) root._finishCancel(); }
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (root._cancelling) return;
            if (responseRequired) {
                if (root._hasPendingSecret) {
                    const sec = root._pendingSecret; root._pendingSecret = ""; root._hasPendingSecret = false;
                    Greetd.respond(sec);
                } else {
                    root._busy = false; root._awaitingPrompt = true; root._echoPrompt = !!echoResponse;
                    root._promptLabel = String(message || "Password").replace(/:?\s*$/, "");
                    root.clearPassword();
                }
            } else if (message) {
                root._setStatus(message, !!error);
            }
        }
        function onAuthFailure(message) {
            if (!root._cancelling) root._resetFailed(message || "Authentication failed — check username or password");
        }
        function onError(err) {
            if (!root._cancelling) root._resetFailed(err || "Greetd connection error");
        }
        function onReadyToLaunch() {
            root._pendingSecret = ""; root._hasPendingSecret = false; root._busy = true; root._authenticated = true;
            root._setStatus("Welcome back", false);
            fadeTimer.restart(); launchTimer.restart();
        }
    }

    Timer { id: cancelFallback; interval: 400; onTriggered: root._finishCancel() }
    Timer { id: fadeTimer; interval: 240; onTriggered: root._exiting = true }
    Timer { id: launchTimer; interval: 380; onTriggered: root._launchNow() }
    Timer {
        id: previewResetTimer; interval: 1800
        onTriggered: {
            root._busy = false; root._authenticated = false; root._exiting = false;
            root._setStatus("Preview mode (not running under greetd)", false);
            root.clearPassword();
        }
    }
    Process {
        id: envProc
        stdout: StdioCollector { onStreamFinished: root._applyEnv(String(this.text || "")) }
    }
}
