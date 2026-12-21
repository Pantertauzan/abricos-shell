pragma Singleton

import Quickshell
import Quickshell.Services.UPower

// Laptop battery state via UPower DBus.
Singleton {
    id: root

    readonly property var device: UPower.displayDevice
    readonly property bool available: !!device && device.ready && device.isLaptopBattery && device.isPresent

    readonly property real percent: {
        if (!available) return 0;
        if (device.energyCapacity > 0)
            return Math.max(0, Math.min(100, device.energy / device.energyCapacity * 100));
        const p = Number(device.percentage);
        if (!isFinite(p) || p <= 0) return 0;
        return Math.max(0, Math.min(100, p <= 1 ? p * 100 : p));
    }
    readonly property bool charging: available && (device.state === UPowerDeviceState.Charging
                                                    || device.state === UPowerDeviceState.PendingCharge)
    readonly property bool full: available && device.state === UPowerDeviceState.FullyCharged
    readonly property bool onBattery: UPower.onBattery
    readonly property bool low: available && !charging && percent <= 15
    readonly property real watts: available ? Math.abs(device.changeRate) : 0
    readonly property real health: available && device.healthSupported ? device.healthPercentage : -1

    readonly property string icon: charging || full ? "battery-charging"
                                 : percent >= 60 ? "battery-full"
                                 : percent >= 25 ? "battery-half" : "battery-low"

    readonly property string stateText: !available ? "No battery"
        : full ? "Fully charged"
        : charging ? "Charging"
        : root.onBattery ? "On battery" : "Plugged in"

    readonly property string timeText: {
        if (!available) return "";
        const secs = charging ? device.timeToFull : device.timeToEmpty;
        if (!(secs > 0)) return "";
        const totalMin = Math.max(1, Math.round(secs / 60));
        const h = Math.floor(totalMin / 60), m = totalMin % 60;
        return (h > 0 ? h + " h " : "") + m + " min" + (charging ? " until full" : " left");
    }
}
