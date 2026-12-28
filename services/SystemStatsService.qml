pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// CPU / RAM usage & CPU temp from /proc and sysfs (FileView), root disk from `df`, NVIDIA GPU from `nvidia-smi`.
Singleton {
    id: root

    readonly property real cpu: _cpu
    readonly property int cpuThreads: _threads
    readonly property int cpuTemp: _cpuTemp
    readonly property real ram: _memTotal > 0 ? Math.max(0, Math.min(100, (_memTotal - _memAvail) / _memTotal * 100)) : 0
    readonly property real ramUsedGiB: Math.max(0, (_memTotal - _memAvail) / 1048576)
    readonly property real ramTotalGiB: Math.max(0, _memTotal / 1048576)
    readonly property real diskUsedGiB: _diskUsedGiB
    readonly property real diskTotalGiB: _diskTotalGiB
    readonly property real disk: _diskTotalGiB > 0 ? Math.max(0, Math.min(100, _diskUsedGiB / _diskTotalGiB * 100)) : 0
    readonly property bool gpuAvailable: !_gpuMissing
    readonly property bool gpuSleeping: _gpuSleeping
    readonly property real gpu: _gpuSleeping ? 0 : _gpuUtil
    readonly property int gpuMemUsedMiB: _gpuSleeping ? 0 : _gpuMemUsed
    readonly property int gpuMemTotalMiB: _gpuMemTotal
    readonly property int gpuTemp: _gpuSleeping ? 0 : _gpuTemp
    readonly property string gpuName: _gpuName
    readonly property int interval: Math.max(1000, Math.min(10000, ConfigService.options.statsInterval))

    property real _cpu: 0
    property int _threads: 0
    property int _cpuTemp: -1
    property string _cpuTempPath: ""
    property bool _cpuTempProbed: false
    property bool _cpuTempReprobed: false
    property real _prevTotal: 0
    property real _prevIdle: 0
    property real _memTotal: 0
    property real _memAvail: 0
    property real _diskUsedGiB: 0
    property real _diskTotalGiB: 0
    property real _lastDiskAt: 0
    property real _gpuUtil: 0
    property int _gpuMemUsed: 0
    property int _gpuMemTotal: 0
    property int _gpuTemp: 0
    property string _gpuName: ""
    property bool _gpuMissing: false
    property bool _gpuSleeping: false
    property int _gpuFails: 0
    property int _cpuUsers: 0
    property int _ramUsers: 0
    property int _diskUsers: 0
    property int _gpuUsers: 0

    function acquire(kind) {
        const needCpu = (kind === "cpu" || kind === "all") && root._cpuUsers === 0;
        const needRam = (kind === "ram" || kind === "all") && root._ramUsers === 0;
        const needDisk = (kind === "disk" || kind === "all") && root._diskUsers === 0;
        const needGpu = (kind === "gpu" || kind === "all") && root._gpuUsers === 0;
        root._count(kind, 1);
        if (needCpu) root._tick("cpu");
        if (needRam) root._tick("ram");
        if (needDisk) root._tick("disk");
        if (needGpu) root._tick("gpu");
    }

    function release(kind) {
        root._count(kind, -1);
        if (root._cpuUsers === 0) { root._prevTotal = 0; root._prevIdle = 0; }
    }

    function _count(kind, d) {
        if (kind === "cpu" || kind === "all") root._cpuUsers = Math.max(0, root._cpuUsers + d);
        if (kind === "ram" || kind === "all") root._ramUsers = Math.max(0, root._ramUsers + d);
        if (kind === "disk" || kind === "all") root._diskUsers = Math.max(0, root._diskUsers + d);
        if (kind === "gpu" || kind === "all") root._gpuUsers = Math.max(0, root._gpuUsers + d);
    }

    function _tick(kind) {
        const all = !kind || kind === "all";
        if (root._cpuUsers > 0 && (all || kind === "cpu")) {
            statFile.reload();
            if (root._cpuTempPath !== "")
                cpuTempFile.reload();
            else if (!root._cpuTempProbed && !cpuTempProbe.running) {
                root._cpuTempProbed = true;
                cpuTempProbe.running = true;
            }
        }
        if (root._ramUsers > 0 && (all || kind === "ram"))
            memFile.reload();
        if (root._diskUsers > 0 && (all || kind === "disk") && !diskProc.running
            && (Date.now() - root._lastDiskAt >= 30000 || root._diskTotalGiB <= 0)) {
            diskProc.running = true;
        }
        if (root._gpuUsers > 0 && (all || kind === "gpu") && !root._gpuMissing) {
            if (gpuProc.running) {
                gpuProc.signal(9);
                root._noteGpuFail(false);
            } else {
                gpuProc.running = true;
            }
        }
    }

    function _noteGpuFail(hard) {
        root._gpuFails += 1;
        if (hard || (root._gpuFails >= 3 && root._gpuName === "")) root._gpuMissing = true;
    }

    function _parseStat(text) {
        const s = String(text ?? "");
        const nl = s.indexOf("\n");
        const first = nl >= 0 ? s.slice(0, nl) : s;
        if (root._threads === 0) root._threads = (s.match(/^cpu\d+\s/gm) ?? []).length;
        const f = first.trim().split(/\s+/).slice(1, 9).map(Number);
        if (f.length < 5 || f.some(x => !isFinite(x))) return;
        const total = f.reduce((a, b) => a + b, 0), idle = f[3] + f[4];
        if (root._prevTotal > 0 && total > root._prevTotal)
            root._cpu = Math.max(0, Math.min(100, (1 - (idle - root._prevIdle) / (total - root._prevTotal)) * 100));
        root._prevTotal = total; root._prevIdle = idle;
    }

    function _parseCpuTemp(text) {
        const s = String(text ?? "").trim();
        if (s === "") return;
        const raw = Number(s);
        if (!isFinite(raw) || raw <= 0) return;
        const c = raw > 1000 ? Math.round(raw / 1000) : Math.round(raw);
        if (c > 0 && c < 150) root._cpuTemp = c;
    }

    function _parseMem(text) {
        const s = String(text ?? "");
        const tot = Number((/^MemTotal:\s+(\d+)/m.exec(s) ?? [0, 0])[1]);
        const avail = Number((/^MemAvailable:\s+(\d+)/m.exec(s) ?? [0, 0])[1]);
        if (tot > 0) { root._memTotal = tot; root._memAvail = Math.max(0, Math.min(tot, avail)); }
    }

    function _parseDisk(text) {
        const lines = String(text ?? "").trim().split(/\r?\n/).filter(l => l.trim() !== "");
        if (lines.length < 2) return;
        const tokens = lines.slice(1).join(" ").trim().split(/\s+/);
        if (tokens.length < 4) return;
        const sizeBytes = Number(tokens[1]);
        const usedBytes = Number(tokens[2]);
        if (!isFinite(sizeBytes) || sizeBytes <= 0 || !isFinite(usedBytes) || usedBytes < 0) return;
        root._diskTotalGiB = sizeBytes / 1073741824;
        root._diskUsedGiB = Math.max(0, Math.min(root._diskTotalGiB, usedBytes / 1073741824));
        root._lastDiskAt = Date.now();
    }

    function _parseGpu(text) {
        const line = String(text ?? "").split("\n").map(l => l.trim()).find(l => l !== "") ?? "";
        if (line === "SUSPENDED") { root._gpuSleeping = true; root._gpuFails = 0; return; }
        if (line === "MISSING") { root._gpuMissing = true; return; }
        const f = line.split(",").map(x => x.trim());
        if (f.length < 5) return;
        const n = v => { const x = Number(v); return isFinite(x) ? x : 0; };
        root._gpuSleeping = false; root._gpuFails = 0;
        root._gpuUtil = Math.max(0, Math.min(100, n(f[0])));
        root._gpuMemUsed = Math.max(0, Math.round(n(f[1])));
        root._gpuMemTotal = Math.max(0, Math.round(n(f[2])));
        root._gpuTemp = Math.max(0, Math.round(n(f[3])));
        root._gpuName = f.slice(4).join(",");
    }

    FileView { id: statFile; path: "/proc/stat"; onLoaded: root._parseStat(statFile.text()) }
    FileView { id: memFile; path: "/proc/meminfo"; onLoaded: root._parseMem(memFile.text()) }
    FileView {
        id: cpuTempFile; path: root._cpuTempPath; printErrors: false
        onLoaded: root._parseCpuTemp(cpuTempFile.text())
        onLoadFailed: {
            if (root._cpuTempPath === "") return;
            root._cpuTempPath = ""; root._cpuTemp = -1;
            if (!root._cpuTempReprobed && !cpuTempProbe.running) { root._cpuTempReprobed = true; cpuTempProbe.running = true; }
        }
    }

    Process {
        id: cpuTempProbe
        command: ["sh", "-c",
            "pick() { [ -r \"$1\" ] && { echo \"$1\"; exit 0; }; }; " +
            "for drv in k10temp zenpower coretemp cpu_thermal thinkpad dell_smm asus-ec-sensors nct6775 it87 acpitz; do " +
            "  for h in /sys/class/hwmon/hwmon*; do " +
            "    [ -r \"$h/name\" ] || continue; read -r n < \"$h/name\" 2>/dev/null || continue; [ \"$n\" = \"$drv\" ] || continue; " +
            "    for lf in \"$h\"/temp*_label; do [ -r \"$lf\" ] || continue; read -r l < \"$lf\" 2>/dev/null || continue; " +
            "      case \"$l\" in Tctl|Tdie|'Package id 0'|CPU|CPUTIN) pick \"${lf%_label}_input\" ;; esac; done; " +
            "    pick \"$h/temp1_input\"; done; done; " +
            "for tz in /sys/class/thermal/thermal_zone*; do [ -r \"$tz/type\" ] || continue; read -r t < \"$tz/type\" 2>/dev/null || continue; " +
            "  case \"$t\" in x86_pkg_temp|TCPU|cpu-thermal|acpitz) pick \"$tz/temp\" ;; esac; done; exit 0"]
        environment: ({ LC_ALL: "C" })
        stdout: StdioCollector {
            onStreamFinished: {
                const p = String(this.text ?? "").trim().split("\n")[0] ?? "";
                if (p.startsWith("/sys/")) root._cpuTempPath = p;
            }
        }
    }

    Process {
        id: gpuProc
        command: ["sh", "-c",
            "susp=0; act=0; for f in /sys/bus/pci/drivers/nvidia/*/power/runtime_status; do " +
            "[ -r \"$f\" ] || continue; read -r s < \"$f\" 2>/dev/null || continue; " +
            "[ \"$s\" = suspended ] && susp=1; [ \"$s\" = active ] && act=1; done; " +
            "[ \"$susp\" = 1 ] && [ \"$act\" = 0 ] && { echo SUSPENDED; exit 0; }; " +
            "command -v nvidia-smi >/dev/null 2>&1 || { echo MISSING; exit 0; }; " +
            "exec nvidia-smi --query-gpu=utilization.gpu,memory.used,memory.total,temperature.gpu,name --format=csv,noheader,nounits"]
        environment: ({ LC_ALL: "C" })
        stdout: StdioCollector { onStreamFinished: root._parseGpu(this.text) }
        onExited: exitCode => { if (exitCode !== 0) root._noteGpuFail(exitCode === 127); }
    }

    Process {
        id: diskProc
        command: ["df", "-B1", "/"]
        environment: ({ LC_ALL: "C" })
        stdout: StdioCollector { onStreamFinished: root._parseDisk(this.text) }
    }

    Timer {
        interval: root.interval; repeat: true
        running: root._cpuUsers > 0 || root._ramUsers > 0 || root._diskUsers > 0 || (root._gpuUsers > 0 && !root._gpuMissing)
        onTriggered: root._tick()
    }
}
