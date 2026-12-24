# abricos-shell (`wayfire` branch)

A Quickshell desktop shell for **Wayfire** with attached curved drawers, a frameless Windows-style centered top taskbar, a bento Start Menu dashboard, draggable desktop widgets, RAM-only clipboard history, and an optional cross-shell `greetd` login manager.

## Features

- **Attached Full-Width Top Bar** with solid curved drop-down drawers fused into the bar edge via inverse concave corners (zero overlap, no roll-up fadeaway, full no-animation mode):
  - **Left (Arch icon + Tray)** -> **Bar Settings** drawer (`General`, `Theme`, `Layout`, `System`) and system tray icons with attached dropdown.
  - **Center (Active Window + Frameless Taskbar)** -> Active window title sits immediately to the left of the centered Windows-style icon-only pinned & running apps (no background box or border) with running/focused underline indicators. Clicking the active window title opens the **Start Menu** bento drawer (`Dashboard | Wi-Fi | Sound | Bluetooth | Notifications | Display | Theme | Apps` + trailing Power button). Left-click on taskbar icons focuses, unminimizes, minimizes, or cycles windows (`Super+1..9`); middle-click or `Ctrl`/`Shift`+click opens a new instance (`Super+Shift+1..9`).
  - **Right (Clock & Status icons)** -> Clickable **Clock / Calendar** dropdown and **Quick Settings** panel with split toggle tiles, inline drill-down subviews (Wi-Fi, Bluetooth, Clipboard), expandable inline Audio Control under the volume slider, volume slider, Animations toggle, and screenshot trigger.
- **Matching Wayfire Window Titlebars (`pixdecor`)** -> `install.sh` installs the Wayfire `pixdecor` decorator plugin and live-syncs active/inactive window titlebar colors, text, button colors, and rounded corners to `~/.config/wayfire/wayfire.ini` whenever you switch themes (toggleable in **Bar Settings → Theme**).
- **Bento Dashboard** combining Weather, System Info (fastfetch-style card), Vertical Clock, Compact Monday-first Calendar, Vertical CPU/RAM/GPU meters, and a tall Media card with rotating circular artwork, progress ring, and Cava visualizer.
- **Start Menu Apps Tab** to search installed programs, pin/unpin apps to the centered top taskbar, reorder pinned slots (`1`..`9`), and manage your pinned launcher strip (`dockApps` stays local across config export/import).
- **Automatic Daemon Detection & Installation**:
  - Automatically detects and works with **NetworkManager** (`nmcli`), **iwd** (`iwctl`), **wpa_supplicant** (`wpa_cli`), and **ConnMan** (`connmanctl`).
  - Automatically detects **BlueZ** (`bluetoothd`, `bluetooth.service`, `bluetoothctl`) and handles `rfkill` unblocking + A2DP/HFP pairing agent (including Bluetooth headset battery status).
  - `install.sh` installs a missing Wi-Fi or Bluetooth daemon automatically if none is present (without replacing existing daemons).
- **Included Subsystems & Helpers**: Screenshots (`grim` + `slurp` + `hyprpicker`), RAM-only Clipboard history (text + images via `wl-clipboard`), Desktop Notifications, Volume OSD, Draggable Desktop Widgets, Wayfire config, keybind & `pixdecor` titlebar theme sync (`~/.config/wayfire/wayfire.ini`), Wallpaper Switcher (`swaybg`), USB Auto-mount (`udisks2`), Single-file Config Export/Import, and standalone cross-shell `greetd` Login Manager (`abricos-wayfire greeter`).

## Install (Arch-based Linux)

```bash
git clone -b wayfire https://github.com/Pantertauzan/abricos-shell.git && cd abricos-shell && bash install.sh
```

On install, Abricos configures:
- **Wayfire `pixdecor`** — installs `pixdecor` (via `wayfire-plugin`, `wayfire-plugin-pixdecor-git`, or Meson/Ninja) so window titlebars automatically match your active Abricos theme.
- `~/.config/wayfire/wayfire.ini` — ensures required `[core]` plugins (`autostart`, `command`, `foreign-toplevel`, `ipc`, `ipc-rules`, plus `pixdecor` when installed) and `xwayland = lazy`, adds `[autostart]` entries (`autostart_wf_shell = false`, `0_abricos_env`, `abricos = abricos-wayfire`), excludes Abricos overlays from `[animate]` fading, syncs `[pixdecor]` titlebar colors, and writes a managed `# BEGIN ABRICOS KEYBINDS ... # END ABRICOS KEYBINDS` block under `[command]` while preserving all of your existing Wayfire settings.
- `~/.config/xdg-desktop-portal/wayfire-portals.conf` — routes `ScreenCast` and `Screenshot` to `xdg-desktop-portal-wlr` for Discord, browser, and OBS screensharing.

Useful installer flags:
- `bash install.sh --check` — inspect detected Wi-Fi/Bluetooth daemons, GPU, audio stack, and dependencies without changing anything.
- `bash install.sh --required` — install required packages only (still ensures Wi-Fi & Bluetooth daemons if absent).
- `bash install.sh --deps-only` — install dependencies only without copying files.
- `bash install.sh --yes` — non-interactive install.
- `bash install.sh --greeter` — also configure the cross-shell Abricos `greetd` login screen.

## Multi-Shell Isolation & Coexistence

`abricos-wayfire` and `abricos-mango` can be installed side by side with zero conflicts:

| Item | Wayfire (`wayfire` branch) |
| --- | --- |
| Shell files | `~/.config/quickshell/abricos-wayfire` |
| User config (single shareable file) | `~/.config/abricos/wayfire/config.json` |
| Dedicated CLI wrapper | `/usr/local/bin/abricos-wayfire` (fallback `~/.local/bin/abricos-wayfire`) |
| Shared session-aware dispatcher | `/usr/local/bin/abricos` (fallback `~/.local/bin/abricos`) |
| Compositor config | `~/.config/wayfire/wayfire.ini` |
| Screensharing portal config | `~/.config/xdg-desktop-portal/wayfire-portals.conf` |
| Shared greeter (optional) | `/usr/share/abricos-greeter`, `/etc/abricos-greeter`, `/var/lib/abricos-greeter` |

- The shared `abricos` dispatcher inspects `ABRICOS_VARIANT`, `WAYFIRE_SOCKET` / `MANGO_INSTANCE_SIGNATURE`, `XDG_CURRENT_DESKTOP` / `XDG_SESSION_DESKTOP`, and running compositor processes to route `abricos` automatically to `abricos-wayfire` or `abricos-mango`.
- Uninstalling `abricos-wayfire` while `abricos-mango` is still installed leaves `abricos-mango`, the shared `abricos` dispatcher, the shared `greetd` greeter, and shared packages/services untouched, and strips only Abricos-managed lines from `~/.config/wayfire/wayfire.ini`.
- The optional `greetd` login manager supports both Wayfire and Mango sessions and pre-selects the session of whichever shell last synced it.

## CLI Commands

- `abricos-wayfire` / `abricos-wayfire -d` / `abricos-wayfire kill` / `abricos-wayfire log -f`
- `abricos-wayfire update` — pull latest from the `wayfire` branch and reinstall in place
- `abricos-wayfire screenshot [region|copy|full|all|window|edit]`
- `abricos-wayfire config` / `abricos-wayfire export [file]` / `abricos-wayfire import <file>` (excludes pinned `dockApps` by default)
- `abricos-wayfire greeter [--disable]` / `abricos-wayfire greeter-preview`
- `abricos-wayfire uninstall [--keep-config] [--keep-packages] [-y]`
- `abricos-wayfire help`
- `abricos ...` — session-aware dispatcher (runs `abricos-wayfire` inside Wayfire)

## Default Wayfire Keybinds

All shell keybinds can be customized in **Bar Settings → System → Keybinds** and are synced to `~/.config/wayfire/wayfire.ini` (and included in `abricos-wayfire export` / `import`).

| Keybind | Action |
| --- | --- |
| `Super` (tap) | Toggle Start Menu (Dashboard) |
| `Super + A` | Toggle Quick Settings |
| `Super + Ctrl + V` | Toggle Quick Settings (Audio Control) |
| `Super + Esc` | Toggle Bar Settings |
| `Super + D` | Toggle App Launcher |
| `Super + V` | Toggle Clipboard History |
| `Super + H` | Toggle Notification Center |
| `Super + P` | Toggle Power Overlay |
| `Super + Shift + S` | Region Screenshot |
| `Super + 1..9` | Focus / cycle / launch taskbar app slot 1..9 |
| `Super + Shift + 1..9` | Open a new instance of taskbar app slot 1..9 |

## Requirements

Required runtime & core tools: `quickshell` (>= 0.3.0), `qt6-declarative`, `qt6-svg`, `xkeyboard-config`, `wayfire`, `python` (`python3` for `wayfire.ini` sync), `systemd`, `udisks2`, `xdg-desktop-portal`, `xdg-desktop-portal-wlr`, `wireplumber` (or native PulseAudio `libpulse`), `pipewire-audio` / `pipewire-pulse`, a Wi-Fi daemon (`networkmanager` or `iwd`, auto-installed if absent), and `bluez` + `bluez-utils` (auto-installed if absent).

Optional tools: `wl-clipboard`, `libnotify`, `grim`, `slurp`, `hyprpicker`, `noto-fonts`, `fontconfig`, `cava`, `swaybg`, `curl`, `nvidia-utils` (NVIDIA GPUs).
