import QtQuick
import Quickshell
import "bar"

// Quickshell only registers QML types for directories reachable through `import` lines.
import "services"
import "services/config"
import "services/audio"
import "services/network"
import "components"
import "modules"
import "modules/tags"
import "modules/tray"
import "modules/taskbar"
import "menus"
import "menus/settings"
import "menus/start"
import "menus/quick"
import "menus/launcher"
import "menus/clipboard"
import "menus/volume"
import "menus/tray"
import "menus/spotify"
import "menus/notifications"
import "menus/network"
import "osd"
import "notifications"
import "widgets"
import "dock"

// Entry point: Abricos Shell — full-width top bar + 3 curved attached drawers + bottom dock.
ShellRoot {
    id: shell

    Component.onCompleted: {
        void ClipboardService.available;
        void MangoThemeService.enabled;
        void KeybindService.syncKey;
        void WallpaperService.currentWallpaper;
        void WeatherService.configured;
        void GreeterSyncService.syncKey;
        void UsbService.hasUsb;
        void NetworkService.backend;
        void BluetoothService.daemonInstalled;
    }

    Variants {
        model: Quickshell.screens

        delegate: Bar {}
    }

    // Desktop / background widgets (WlrLayer.Bottom; unloaded when disabled or empty).
    LazyLoader {
        active: WidgetService.enabled && WidgetService.activeCount > 0
        onActiveChanged: if (!active) PopupService.scheduleGc()

        DesktopWidgetsLayer {}
    }

    // Bottom App Dock (WlrLayer.Top; Hidden / Smart / Always; unloaded when off or empty).
    LazyLoader {
        active: DockService.active
        onActiveChanged: if (!active) PopupService.scheduleGc()

        DockLayer {}
    }

    // Notification popups (loaded only while notifications are visible).
    LazyLoader {
        active: NotificationService.enabled && NotificationService.popups.length > 0
        onActiveChanged: if (!active) PopupService.scheduleGc()

        NotificationPopups {}
    }

    // Keybind hooks (`abricos ipc call bar <function>`), see bar/BarIpc.qml.
    BarIpc {}
}
