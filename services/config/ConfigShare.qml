import QtQuick
import Quickshell
import Quickshell.Io

// Non-visual helper owned by ConfigService for legacy migration and portable single-file export/import.
Scope {
    id: share

    property string configPath: ""
    readonly property bool busy: migrateProc.running || exportProc.running || importProc.running
    readonly property string statusText: _statusText
    readonly property string _scriptPath: Quickshell.shellPath("scripts/config-share.sh")

    property string _statusText: ""
    property string _outBuf: ""
    property string _errBuf: ""

    signal migrationDone(bool migrated)
    signal importDone(bool ok, string message)

    function runLegacyInit() {
        if (migrateProc.running || share.configPath === "")
            return;
        migrateProc.command = ["bash", share._scriptPath, "init", Quickshell.shellPath(""), share.configPath];
        migrateProc.running = true;
    }

    function exportShareable(outPath, includePrivate) {
        if (share.busy || share.configPath === "")
            return;
        share._outBuf = "";
        share._errBuf = "";
        share._statusText = "Exporting…";
        const args = ["bash", share._scriptPath, "export", share.configPath];
        if (outPath && String(outPath).trim() !== "")
            args.push(String(outPath).trim());
        if (includePrivate)
            args.push("--include-private");
        exportProc.command = args;
        exportProc.running = true;
    }

    function importFromFile(inPath, overwritePrivate) {
        const src = String(inPath ?? "").trim();
        if (share.busy || share.configPath === "" || src === "")
            return;
        share._outBuf = "";
        share._errBuf = "";
        share._statusText = "Importing…";
        const args = ["bash", share._scriptPath, "import", share.configPath, src];
        if (overwritePrivate)
            args.push("--overwrite-private");
        importProc.command = args;
        importProc.running = true;
    }

    function copyPathToClipboard() {
        if (share.configPath === "")
            return;
        Quickshell.execDetached(["sh", "-c",
            "command -v wl-copy >/dev/null 2>&1 && printf '%s' \"$1\" | wl-copy", "sh", share.configPath]);
        share._statusText = "Copied path to clipboard";
        clearStatusTimer.restart();
    }

    Process {
        id: migrateProc
        onExited: exitCode => {
            migrateProc.command = [];
            share.migrationDone(exitCode === 0);
        }
    }

    Process {
        id: exportProc
        stdout: StdioCollector { onStreamFinished: share._outBuf = String(this.text || "").trim() }
        stderr: StdioCollector { onStreamFinished: share._errBuf = String(this.text || "").trim() }
        onExited: exitCode => {
            exportProc.command = [];
            if (exitCode === 0) {
                const dest = share._outBuf || "~/abricos-config.json";
                const home = Quickshell.env("HOME") || "";
                const pretty = (home !== "" && dest.startsWith(home + "/")) ? ("~/" + dest.slice(home.length + 1)) : dest;
                share._statusText = "Exported to " + pretty;
            } else {
                share._statusText = share._errBuf || "Export failed";
            }
            clearStatusTimer.restart();
        }
    }

    Process {
        id: importProc
        stdout: StdioCollector { onStreamFinished: share._outBuf = String(this.text || "").trim() }
        stderr: StdioCollector { onStreamFinished: share._errBuf = String(this.text || "").trim() }
        onExited: exitCode => {
            importProc.command = [];
            const ok = exitCode === 0;
            share._statusText = ok ? "Imported settings" : (share._errBuf || "Import failed");
            share.importDone(ok, share._statusText);
            clearStatusTimer.restart();
        }
    }

    Timer {
        id: clearStatusTimer
        interval: 6000
        onTriggered: share._statusText = ""
    }
}
