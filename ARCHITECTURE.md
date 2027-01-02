# Quicky Shell — Architecture & Contracts

Quickshell desktop shell (`quicky-shell`) for MangoWM (`mmsg`).

## Directory Structure

```text
shell.qml                  ShellRoot entry point; imports every UI directory + lazy layers + BarIpc
bar/
  Bar.qml                  Full-width top-attached PanelWindow per monitor hosting the 3 curved drawers
  BarIpc.qml               IpcHandler ("bar") for keybinds & CLI calls
services/                  pragma Singleton state/IPC services (hand-written qmldir)
  audio/                   AudioChannel, AudioStreams, AudioCommands.js
  clipboard/               capture.sh (RAM-only wl-paste watcher)
  config/                  ConfigShare (single-file export/import/migration)
  network/                 NetworkCommands.js (nm/iwd/wpa/connman), WifiConnector, WiredStatus
components/                Theme-aware reusable primitives
  ConcaveCorner.qml        Inverse quarter-circle Canvas fillets for seamless curved ears
  AttachedDrawer.qml       Clipped up-to-down top-attached drawer PanelWindow
  CenterOverlay.qml        Centered/anchored modal overlay PanelWindow
  CookiePlayButton.qml     M3 Expressive 10-lobe scalloped play/pause button
  DrawerTabBar.qml         Icon-over-label navigation tab bar with accent highlight and sliding underline
modules/                   Top-bar widgets (ArchButton, WorkspaceDots, TrayStrip, WindowTrigger, ClockCluster, QuickSettingsTrigger)
  tags/TagDot.qml
  tray/TrayItemTile.qml
menus/
  BarSettingsMenu.qml      Centered draggable Quicky Settings window with left sidebar (General, Theme, Layout, Notifications, System)
  StartMenu.qml            Center attached drawer (mirrored tab order: Dashboard -> Dock + Power)
  QuickSettingsMenu.qml    Android 16 / M3 Expressive drawer with shape-morphing tiles, screen & keyboard backlight sliders, power profiles, and inline subviews
  PowerOverlay.qml         Centered power actions modal
  LauncherMenu.qml         Fallback app launcher modal
  ClipboardMenu.qml        Fallback clipboard modal
  TrayMenu.qml             System tray context menu
  start/                   Bento dashboard cards + migrated Start Menu pages
  settings/                Quicky Settings tabs
  quick/                   Shape-morphing QuickToggleTile + inline Wi-Fi/BT/Audio/Clipboard subviews
dock/                      Bottom-flush curved-ear App Dock (Hidden / Smart / Always)
notifications/             Toast notification popup window & cards
osd/                       Click-through pill volume/brightness/kbdBrightness OSD meter
widgets/                   Draggable desktop widgets (WlrLayer.Bottom)
greeter/                   Standalone greetd login screen (own qmldir + shell.qml)
themes/                    8 built-in JSON color/wallpaper presets (default: Nord Frost)
scripts/                   CLI & daemon helper scripts (bt-helper, wifi-connect, screenshot, etc.)
assets/                    Icons (default & minimal SVG packs), wallpapers, mascot
```

## Key Design Contracts

- **Single User Config:** `~/.config/quicky/config.json` (`QUICKY_CONFIG` override), managed by `ConfigService` (`ConfigDefaults.js` defines defaults and `JsonAdapter` mirrors every key).
- **Hand-written `services/qmldir`:** Every `pragma Singleton` in `services/` must be listed in `services/qmldir`.
- **Directory Registration:** Every QML directory must be imported from `shell.qml`.
- **No Double-Alpha Seams:** `AttachedDrawer` starts at `topMargin: Theme.barHeight`, and `ConcaveCorner` ears are siblings positioned flush outside `bg` (`x: -width` / `x: bg.width`).
- **One Open Popup:** `PopupService` tracks `activeId`, `settingsTab`, `startTab`, and `quickSubview`. `LazyMenu` keeps closed drawers unloaded and waits `Theme.durSlow + 220` ms for slide-up close animations.
- **Start Menu Tab Order (Mirrored):** `["home", "wifi", "sound", "bluetooth", "notifications", "display", "theme", "dock"]` with trailing Power action on the right.
- **Multi-Backend Detection:**
  - `NetworkService` + `services/network/NetworkCommands.js` auto-detects `NetworkManager`, `iwd`, `wpa_supplicant` (including `/run/wpa_supplicant` / `/var/run/wpa_supplicant` control dir), and `ConnMan`, exposing `backend`, `backendLabel`, `daemonPath`, `wifiDevice`, and `wpaCtrlDir`.
  - `BluetoothService` + `scripts/bt-helper.sh detect` auto-detects BlueZ binary/unit paths, active/enabled status, and `rfkill` soft/hard block state, automatically running `rfkill unblock bluetooth` when toggled on while blocked.
