import QtQuick
import Quickshell
import Quickshell.Io
import "../services"

// `abricos-wayfire ipc call bar <function> [args]`
// Default Wayfire binds (synced to ~/.config/wayfire/wayfire.ini):
//   <super>                    abricos-wayfire ipc call bar toggleMenu start
//   <super> KEY_A              abricos-wayfire ipc call bar toggleMenu quickSettings
//   <super> <ctrl> KEY_V       abricos-wayfire ipc call bar toggleAudio
//   <super> KEY_ESC            abricos-wayfire ipc call bar toggleMenu settings
//   <super> KEY_D              abricos-wayfire ipc call bar toggleMenu launcher
//   <super> KEY_V              abricos-wayfire ipc call bar toggleMenu clipboard
//   <super> KEY_H              abricos-wayfire ipc call bar toggleMenu notifications
//   <super> KEY_P              abricos-wayfire ipc call bar togglePower
//   <super> <shift> KEY_S      abricos-wayfire screenshot
//   <super> KEY_1..KEY_9       abricos-wayfire ipc call bar launchApp 1..9
//   <super> <shift> KEY_1..9   abricos-wayfire ipc call bar launchAppNew 1..9
IpcHandler {
    target: "bar"

    function focusedScreen(): string {
        const screens = Array.from(Quickshell.screens ?? []);
        const want = String(WindowService.focusedMonitor ?? "").trim();
        if (want !== "") {
            const exact = screens.find(s => s && s.name === want);
            if (exact) return exact.name;
            const lower = want.toLowerCase();
            const ci = screens.find(s => s && String(s.name ?? "").toLowerCase() === lower);
            if (ci) return ci.name;
        }
        return screens.length > 0 && screens[0] ? screens[0].name : "";
    }

    function toggleMenu(name: string): void {
        const scr = focusedScreen();
        const key = String(name || "").trim();
        if (key === "quick" || key === "quickSettings") {
            PopupService.quickSubview = "";
            PopupService.quickAudioOpen = false;
            PopupService.toggle(PopupService.makeId("quickSettings", scr));
        } else if (key === "network" || key === "wifi") {
            PopupService.quickSubview = "wifi";
            PopupService.quickAudioOpen = false;
            PopupService.open(PopupService.makeId("quickSettings", scr));
        } else if (key === "bluetooth") {
            PopupService.quickSubview = "bluetooth";
            PopupService.quickAudioOpen = false;
            PopupService.open(PopupService.makeId("quickSettings", scr));
        } else if (key === "volume" || key === "audio" || key === "sound") {
            PopupService.quickSubview = "";
            PopupService.quickAudioOpen = true;
            PopupService.open(PopupService.makeId("quickSettings", scr));
        } else if (key === "notifications") {
            PopupService.startTab = "notifications";
            PopupService.toggle(PopupService.makeId("start", scr));
        } else if (key === "calendar") {
            PopupService.toggle(PopupService.makeId("calendar", scr));
        } else if (key === "start") {
            PopupService.startTab = "home";
            PopupService.toggle(PopupService.makeId("start", scr));
        } else if (key === "cpu" || key === "ram" || key === "gpu" || key === "monitor") {
            PopupService.startTab = "home";
            PopupService.open(PopupService.makeId("start", scr));
        } else {
            PopupService.toggle(PopupService.makeId(key, scr));
        }
    }

    function toggleAudio(): void {
        const scr = focusedScreen();
        const id = PopupService.makeId("quickSettings", scr);
        if (PopupService.isOpen(id) && PopupService.quickAudioOpen) {
            PopupService.close();
        } else {
            PopupService.quickSubview = "";
            PopupService.quickAudioOpen = true;
            PopupService.open(id);
        }
    }

    function togglePower(): void {
        PopupService.toggle(PopupService.makeId("powerOverlay", focusedScreen()));
    }

    function launchApp(slot: int): void {
        if (DockService.activateSlot(slot, false))
            PopupService.close();
    }

    function launchAppNew(slot: int): void {
        if (DockService.activateSlot(slot, true))
            PopupService.close();
    }

    function launchDock(slot: int): void {
        launchApp(slot);
    }

    function screenshot(mode: string): void {
        Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/screenshot.sh"), mode || "region"]);
    }

    function closeMenus(): void {
        PopupService.close();
    }

    function applyPreset(name: string): void {
        ConfigService.applyPreset(name);
    }

    function setScale(value: real): void {
        const s = Number(value);
        if (!isFinite(s)) return;
        ConfigService.set("uiScale", Math.round(Math.max(0.5, Math.min(2.0, s)) * 100) / 100);
    }

    function toggleBluetooth(): void { BluetoothService.toggle(); }

    function volumeUp(): void {
        AudioService.changeVolume(0.05);
        OsdService.show("volume", focusedScreen());
    }
    function volumeDown(): void {
        AudioService.changeVolume(-0.05);
        OsdService.show("volume", focusedScreen());
    }
    function toggleMute(): void {
        AudioService.toggleMute();
        OsdService.show("volume", focusedScreen());
    }

    function clearNotifications(): void { NotificationService.clearAll(); }
    function clearClipboard(): void { ClipboardService.clear(); }
    function toggleWidgets(): void { WidgetService.toggleEnabled(); }
    function toggleWidgetsLock(): void { WidgetService.toggleLocked(); }
    function resetWidgets(): void { WidgetService.resetAll(); }
    function resetSettings(): void { ConfigService.resetDefaults(); }
}
