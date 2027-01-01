pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Laptop battery state via UPower DBus with lightweight sysfs fallback (/sys/class/power_supply/BAT*).
Singleton {
    id: root

    readonly property var device: UPower.displayDevice
    readonly property bool _upowerReady: !!device && device.ready && device.isLaptopBattery && device.isPresent
    readonly property bool available: root._upowerReady || root._sysAvailable

    property bool _sysAvailable: false
    property real _sysPercent: 0
    property bool _sysCharging: false
    property bool _sysFull: false
    property bool _sysOnBattery: false
    property real _sysWatts: 0
    property bool _sysProbed: false

    readonly property real percent: {
        if (root._upowerReady) {
            if (device.energyCapacity > 0)
                return Math.max(0, Math.min(100, device.energy / device.energyCapacity * 100));
            const p = Number(device.percentage);
            if (!isFinite(p) || p <= 0) return 0;
            return Math.max(0, Math.min(100, p <= 1 ? p * 100 : p));
        }
        return root._sysAvailable ? root._sysPercent : 0;
    }
    readonly property bool charging: root._upowerReady
        ? (device.state === UPowerDeviceState.Charging || device.state === UPowerDeviceState.PendingCharge)
        : (root._sysAvailable && root._sysCharging)
    readonly property bool full: root._upowerReady
        ? (device.state === UPowerDeviceState.FullyCharged)
        : (root._sysAvailable && root._sysFull)
    readonly property bool onBattery: root._upowerReady
        ? UPower.onBattery
        : (root._sysAvailable && root._sysOnBattery)
    readonly property bool low: available && !charging && !full && percent <= 15
    readonly property real watts: root._upowerReady ? Math.abs(device.changeRate) : (root._sysAvailable ? root._sysWatts : 0)
    readonly property real health: root._upowerReady && device.healthSupported ? device.healthPercentage : -1

    readonly property string icon: charging || full ? "battery-charging"
                                 : percent >= 60 ? "battery-full"
                                 : percent >= 25 ? "battery-half" : "battery-low"

    readonly property string stateText: !available ? "No battery"
        : full ? "Fully charged"
        : charging ? "Charging"
        : root.onBattery ? "On battery" : "Plugged in"

    readonly property string timeText: {
        if (!root._upowerReady) return "";
        const secs = charging ? device.timeToFull : device.timeToEmpty;
        if (!(secs > 0)) return "";
        const totalMin = Math.max(1, Math.round(secs / 60));
        const h = Math.floor(totalMin / 60), m = totalMin % 60;
        return (h > 0 ? h + " h " : "") + m + " min" + (charging ? " until full" : " left");
    }

    function _parseSys(text) {
        const lines = String(text ?? "").trim().split("\n");
        let found = false, pct = 0, status = "", powerUw = 0;
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            if (line === "FOUND=1") found = true;
            else if (line.startsWith("CAP=")) {
                const v = Number(line.slice(4).trim());
                if (isFinite(v)) pct = Math.max(0, Math.min(100, v));
            } else if (line.startsWith("STATUS=")) {
                status = line.slice(7).trim().toLowerCase();
            } else if (line.startsWith("POWER=")) {
                const w = Number(line.slice(6).trim());
                if (isFinite(w) && w > 0) powerUw = w / 1000000;
            }
        }
        root._sysProbed = true;
        root._sysAvailable = found;
        root._sysPercent = pct;
        root._sysCharging = (status === "charging");
        root._sysFull = (status === "full");
        root._sysOnBattery = (status === "discharging");
        root._sysWatts = powerUw;
    }

    Process {
        id: sysProbe
        command: ["sh", "-c",
            "for ps in /sys/class/power_supply/*; do " +
            "  [ -r \"$ps/type\" ] || continue; " +
            "  read -r t < \"$ps/type\" 2>/dev/null || continue; " +
            "  [ \"$t\" = \"Battery\" ] || continue; " +
            "  if [ -r \"$ps/scope\" ]; then " +
            "    read -r sc < \"$ps/scope\" 2>/dev/null || sc=\"\"; " +
            "    [ \"$sc\" = \"Device\" ] && continue; " +
            "  fi; " +
            "  echo FOUND=1; " +
            "  [ -r \"$ps/capacity\" ] && printf 'CAP=%s\\n' \"$(cat \"$ps/capacity\" 2>/dev/null || echo 0)\"; " +
            "  [ -r \"$ps/status\" ] && printf 'STATUS=%s\\n' \"$(cat \"$ps/status\" 2>/dev/null || echo unknown)\"; " +
            "  [ -r \"$ps/power_now\" ] && printf 'POWER=%s\\n' \"$(cat \"$ps/power_now\" 2>/dev/null || echo 0)\"; " +
            "  exit 0; " +
            "done; echo FOUND=0"]
        stdout: StdioCollector { onStreamFinished: root._parseSys(this.text) }
    }

    Timer {
        interval: 15000
        repeat: true
        running: root._sysAvailable && !root._upowerReady
        onTriggered: if (!sysProbe.running) sysProbe.running = true
    }

    Component.onCompleted: {
        if (!root._upowerReady) sysProbe.running = true;
    }
    onDeviceChanged: {
        if (!root._upowerReady && !root._sysProbed && !sysProbe.running)
            sysProbe.running = true;
    }
}
