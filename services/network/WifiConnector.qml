import QtQuick
import Quickshell
import Quickshell.Io

// Handles Wi-Fi actions (connect/password/hidden/disconnect/radio toggle) and prompt state.
// Owned by NetworkService; synchronizes stderr + exitCode so error messages never race exit.
Scope {
    id: conn

    property string backend: "none"
    property string wifiDevice: ""
    property string wpaCtrlDir: ""
    property bool wifiEnabled: false
    property bool polling: false
    readonly property string _connectScript: Quickshell.shellPath("scripts/wifi-connect.sh")

    property bool busy: false
    property string connectingSsid: ""
    property string lastError: ""
    property bool promptOpen: false
    property string promptSsid: ""
    property bool promptNew: false

    property bool _isConnect: false
    property string _targetSsid: ""
    property bool _exited: false
    property int _exitCode: 0
    property var _errText: null

    signal finished(bool startFailed)

    function openPrompt(ssid, isNew) {
        conn.lastError = "";
        conn.promptSsid = String(ssid ?? "").trim();
        conn.promptNew = !!isNew || conn.promptSsid === "";
        conn.promptOpen = true;
    }

    function closePrompt() {
        conn.promptOpen = false;
        conn.promptSsid = "";
        conn.promptNew = false;
        conn.lastError = "";
    }

    function clearError() { conn.lastError = ""; }

    function runAction(cmd) {
        return conn._start(cmd, null, false, "");
    }

    function connect(ssid, secure) {
        const name = String(ssid ?? "").trim();
        if (name === "" || !conn.wifiEnabled || !conn.polling) return;
        const sec = (secure === undefined) ? true : !!secure;
        conn.lastError = "";
        conn._start(["bash", conn._connectScript, conn.backend, conn.wifiDevice, name, "0", sec ? "1" : "0", conn.wpaCtrlDir],
                    { LC_ALL: "C.UTF-8", ABRICOS_WIFI_PASS: "" }, true, name);
    }

    function connectWithPassword(ssid, password, hidden) {
        const name = String(ssid ?? "").trim();
        if (name === "") { conn.lastError = "Enter a network name (SSID)."; return; }
        if (!conn.wifiEnabled || !conn.polling) { conn.lastError = "Turn on Wi-Fi first."; return; }
        const pass = String(password ?? "");
        const hid = !!hidden ? "1" : "0";
        conn.lastError = "";
        conn._start(["bash", conn._connectScript, conn.backend, conn.wifiDevice, name, hid, pass !== "" ? "1" : "0", conn.wpaCtrlDir],
                    { LC_ALL: "C.UTF-8", ABRICOS_WIFI_PASS: pass }, true, name);
    }

    function _start(cmd, envObj, isConnect, targetSsid) {
        if (conn.busy || !cmd || cmd.length === 0) return false;
        conn.busy = true;
        conn._isConnect = !!isConnect;
        conn._targetSsid = targetSsid || "";
        conn.connectingSsid = conn._isConnect ? conn._targetSsid : "";
        conn._exited = false;
        conn._exitCode = 0;
        conn._errText = null;
        actionProc.began = false;
        actionProc.environment = envObj || ({ LC_ALL: "C.UTF-8" });
        actionProc.command = cmd;
        actionProc.running = true;
        return true;
    }

    function _settle() {
        if (!conn._exited || conn._errText === null) return;
        const code = conn._exitCode, err = String(conn._errText || "").trim();
        const wasConn = conn._isConnect, target = conn._targetSsid;
        conn._exited = false; conn._errText = null;
        actionProc.environment = ({ LC_ALL: "C.UTF-8" });
        conn.busy = false; conn.connectingSsid = ""; conn._isConnect = false;
        if (wasConn) {
            if (code === 0) conn.closePrompt();
            else if (code === 3) conn.openPrompt(target, false);
            else conn.lastError = err || ("Failed to connect to " + target);
        }
        conn.finished(false);
    }

    Process {
        id: actionProc
        property bool began: false
        environment: ({ LC_ALL: "C.UTF-8" })
        stderr: StdioCollector { onStreamFinished: { conn._errText = this.text; conn._settle(); } }
        onStarted: actionProc.began = true
        onExited: exitCode => { conn._exitCode = exitCode; conn._exited = true; conn._settle(); }
        onRunningChanged: {
            if (!running && !began && conn.busy) {
                actionProc.environment = ({ LC_ALL: "C.UTF-8" });
                conn.busy = false; conn.connectingSsid = ""; conn._isConnect = false;
                conn.lastError = "Could not run Wi-Fi helper.";
                conn.finished(true);
            }
        }
    }
}
