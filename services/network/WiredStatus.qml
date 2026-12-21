import QtQuick
import Quickshell
import Quickshell.Io

// Wired (ethernet) link state, polled while `active` (backs off to 30 s when no ethernet NIC exists).
Scope {
    id: root

    property bool active: false
    property bool useNm: true
    property bool detailActive: false
    readonly property bool connected: _nmName !== "" || _link !== ""
    readonly property string connection: _nmName !== "" ? _nmName : _link

    property string _nmName: ""
    property string _link: ""
    property bool _hasWiredHw: true
    property bool _nmMissing: false
    property bool _nmSynced: false

    onActiveChanged: {
        if (root.active) {
            root._nmMissing = false;
            root._nmSynced = false;
            root._hasWiredHw = true;
        } else {
            root._nmName = root._link = "";
        }
    }
    onUseNmChanged: {
        if (root.useNm) {
            root._nmMissing = false;
            root._nmSynced = false;
            if (root.active) root._refreshNm();
        } else {
            root._nmName = "";
        }
    }
    onDetailActiveChanged: if (root.detailActive && root.active) { root._refreshNm(); if (root._link === "" && !sysProc.running) sysProc.running = true; }

    function refresh() {
        if (!root.active) return;
        if (root._link !== "") linkFile.reload();
        else if (!sysProc.running) sysProc.running = true;
        if (root.detailActive || !root._nmSynced) root._refreshNm();
    }

    function _onLinkDown() {
        if (root._link === "") return;
        root._link = "";
        root._refreshNm();
        if (root.active && !sysProc.running) sysProc.running = true;
    }

    function _refreshNm() {
        if (root.active && root.useNm && !root._nmMissing && !nmProc.running)
            nmProc.running = true;
    }

    function _parseNm(text) {
        let name = "";
        for (const line of String(text ?? "").split("\n")) {
            const f = line.replace(/\r$/, "").split(":");
            if (f[0] === "ethernet" && /^connected/.test(f[1] ?? "")) {
                name = f.slice(2).join(":").replace(/\\(.)/g, "$1") || "Ethernet";
                break;
            }
        }
        root._nmName = name;
        root._nmSynced = true;
    }

    function _parseSys(text) {
        let hasHw = false;
        let first = "";
        for (const raw of String(text ?? "").split("\n")) {
            const s = raw.trim();
            if (s === "HW=1") { hasHw = true; continue; }
            if (s === "HW=0") { hasHw = false; continue; }
            if (s !== "" && first === "") first = s;
        }
        root._hasWiredHw = hasHw || first !== "";
        const changed = first !== root._link;
        root._link = first;
        if (changed) root._refreshNm();
    }

    FileView {
        id: linkFile
        path: root.active && root._link !== "" ? "/sys/class/net/" + root._link + "/operstate" : ""
        printErrors: false
        onLoaded: { if (String(linkFile.text() ?? "").trim() !== "up") root._onLinkDown(); }
        onLoadFailed: if (linkFile.path !== "") root._onLinkDown()
    }

    Process {
        id: sysProc
        command: ["sh", "-c",
            "hw=0; for i in /sys/class/net/*; do " +
            "[ -e \"$i/device\" ] || continue; " +
            "[ -d \"$i/wireless\" ] && continue; [ -e \"$i/phy80211\" ] && continue; " +
            "read -r t < \"$i/type\" 2>/dev/null && [ \"$t\" = 1 ] || continue; " +
            "hw=1; read -r s < \"$i/operstate\" 2>/dev/null && [ \"$s\" = up ] && echo \"${i##*/}\"; " +
            "done; echo \"HW=$hw\""]
        stdout: StdioCollector { onStreamFinished: root._parseSys(this.text) }
    }

    Process {
        id: nmProc
        property bool began: false
        command: ["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device"]
        environment: ({ LC_ALL: "C.UTF-8" })
        stdout: StdioCollector { onStreamFinished: root._parseNm(this.text) }
        onStarted: nmProc.began = true
        onRunningChanged: {
            if (nmProc.running) return;
            if (!nmProc.began) root._nmMissing = true;
            nmProc.began = false;
        }
    }

    Timer {
        interval: (root._link !== "" || root._hasWiredHw || root.detailActive) ? 5000 : 30000
        repeat: true
        triggeredOnStart: true
        running: root.active
        onTriggered: root.refresh()
    }
}
