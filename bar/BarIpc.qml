import QtQuick
import Quickshell
import Quickshell.Io
import "../services"

// `quicky-mango_stacking ipc call bar <function> [args]`
// Default mango_stacking binds:
//   bindr=SUPER,Super_L,spawn,quicky-mango_stacking ipc call bar toggleMenu start
//   bind=SUPER,a,spawn,quicky-mango_stacking ipc call bar toggleMenu quickSettings
//   bind=SUPER+CTRL,v,spawn,quicky-mango_stacking ipc call bar toggleAudio
//   bind=SUPER,Escape,spawn,quicky-mango_stacking ipc call bar toggleMenu settings
//   bind=SUPER,d,spawn,quicky-mango_stacking ipc call bar toggleMenu launcher
//   bind=SUPER,v,spawn,quicky-mango_stacking ipc call bar toggleMenu clipboard
//   bind=SUPER,h,spawn,quicky-mango_stacking ipc call bar toggleMenu notifications
//   bind=SUPER,p,spawn,quicky-mango_stacking ipc call bar togglePower
//   bind=SUPER+SHIFT,s,spawn,quicky-mango_stacking screenshot
//   bind=SUPER,Tab,spawn,quicky-mango_stacking ipc call bar nextWorkspace
//   bind=SUPER+SHIFT,Tab,spawn,quicky-mango_stacking ipc call bar prevWorkspace
//   bind=CTRL+SHIFT,1..9,spawn,quicky-mango_stacking ipc call bar launchDock 1..9
IpcHandler {
    target: "bar"

    function focusedScreen(): string {
        const screens = Array.from(Quickshell.screens ?? []);
        const want = String(MangoService.focusedMonitor ?? "").trim();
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
        } else if (key === "battery" || key === "brightness") {
            PopupService.quickSubview = "";
            PopupService.quickAudioOpen = false;
            PopupService.toggle(PopupService.makeId("quickSettings", scr));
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

    function nextWorkspace(): void {
        if (ConfigService.options.superTabWorkspaceScroll)
            MangoService.cycleTag(focusedScreen(), 1);
    }

    function prevWorkspace(): void {
        if (ConfigService.options.superTabWorkspaceScroll)
            MangoService.cycleTag(focusedScreen(), -1);
    }

    function launchDock(slot: int): void {
        if (DockService.activateSlot(slot))
            PopupService.close();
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

    function setPowerProfile(name: string): void { PowerProfileService.set(name); }
    function cyclePowerProfile(): void { PowerProfileService.cycle(); }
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
    function brightnessUp(): void {
        BrightnessService.changeBrightness(0.05);
        OsdService.show("brightness", focusedScreen());
    }
    function brightnessDown(): void {
        BrightnessService.changeBrightness(-0.05);
        OsdService.show("brightness", focusedScreen());
    }
    function kbdBrightnessUp(): void {
        BrightnessService.changeKbdBrightness(0.1);
        OsdService.show("kbdBrightness", focusedScreen());
    }
    function kbdBrightnessDown(): void {
        BrightnessService.changeKbdBrightness(-0.1);
        OsdService.show("kbdBrightness", focusedScreen());
    }

    function clearNotifications(): void { NotificationService.clearAll(); }
    function clearClipboard(): void { ClipboardService.clear(); }
    function toggleWidgets(): void { WidgetService.toggleEnabled(); }
    function toggleWidgetsLock(): void { WidgetService.toggleLocked(); }
    function resetWidgets(): void { WidgetService.resetAll(); }
    function resetSettings(): void { ConfigService.resetDefaults(); }
}
