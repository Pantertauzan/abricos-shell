# abricos-shell

A Quickshell desktop shell for **MangoWM** with attached curved drawers, a bento Start Menu dashboard, smart frameless app dock, draggable desktop widgets, RAM-only clipboard history, and an optional `greetd` login manager.

## Features

- **Attached Full-Width Top Bar** with solid curved drop-down drawers fused into the bar edge via inverse concave corners (zero overlap, no roll-up fadeaway, full no-animation mode):
  - **Left (Arch icon)** -> **Bar Settings** drawer with horizontal icon+label sliding tabs (`General`, `Theme`, `Layout`, `System`), including `Box Radius`, `Box Padding`, `Ear Fillet`, `Animation Speed`, and customizable shell keybinds.
  - **Center (Current window / Desktop)** -> **Start Menu** bento drawer (`Dashboard | Wi-Fi | Sound | Bluetooth | Notifications | Display | Theme | Dock` + trailing Power button) with an integrated app search bar and theme/wallpaper picker.
  - **Right (Clock & Status icons)** -> Clickable **Clock / Calendar** dropdown and **Quick Settings** panel with split toggle tiles, inline drill-down subviews (Wi-Fi, Bluetooth, Clipboard), expandable inline Audio Control under the volume slider, brightness/volume sliders, and screenshot trigger.
- **Bento Dashboard** combining Weather, System Info (fastfetch-style card), Vertical Clock, Compact Monday-first Calendar, Vertical CPU/RAM/GPU meters, and a tall Media card with rotating circular artwork, progress ring, and Cava visualizer.
- **Smart Frameless Bottom App Dock** supporting **Hidden** (`off`), **Smart** (`start` / empty desktop), and **Always** (`always`) visibility modes. Clicking an icon focuses the running window/workspace (`Ctrl+Click` opens a new instance), and `Ctrl+Shift+1..9` activates or launches pinned apps by slot.
- **Automatic Daemon Detection & Installation**:
  - Automatically detects and works with **NetworkManager** (`nmcli`), **iwd** (`iwctl`), **wpa_supplicant** (`wpa_cli`), and **ConnMan** (`connmanctl`).
  - Automatically detects **BlueZ** (`bluetoothd`, `bluetooth.service`, `bluetoothctl`) and handles `rfkill` unblocking + A2DP/HFP pairing agent.
  - `install.sh` installs a missing Wi-Fi or Bluetooth daemon automatically if none is present (without replacing existing daemons).
- **Included Subsystems & Helpers**: Screenshots (`grim` + `slurp` + `hyprpicker`), RAM-only Clipboard history (text + images via `wl-clipboard`), Desktop Notifications, Level OSD, Draggable Desktop Widgets, MangoWM Border Sync, Wallpaper Switcher (`swaybg`), USB Auto-mount (`udisks2`), Single-file Config Export/Import (pinned `dockApps` stay local), and standalone cross-shell `greetd` Login Manager (`abricos-mango greeter`).

## Install (Arch-based Linux)

```bash
git clone https://github.com/Pantertauzan/abricos-shell.git
cd abricos-shell
bash install.sh
```

The default branch is `mango`. On install, Abricos writes its MangoWM config to `~/.config/mango/cfg/abricos-quickshell.conf` (including `xwayland_persistence=0` for on-demand XWayland, layer rules for Abricos/Quickshell surfaces, and default `abricos-mango` keybinds).

Useful installer flags:
- `bash install.sh --check` — inspect hardware, detected Wi-Fi/Bluetooth daemons, and dependencies without changing anything.
- `bash install.sh --required` — install required packages only (still ensures Wi-Fi & Bluetooth daemons if absent).
- `bash install.sh --deps-only` — install dependencies only without copying files.
- `bash install.sh --yes` — non-interactive install.
- `bash install.sh --greeter` — also configure the Abricos `greetd` login screen.

### Paths

| Item | Path |
| --- | --- |
| Shell files | `~/.config/quickshell/abricos-mango` |
| User config (single shareable file) | `~/.config/abricos/mango/config.json` |
| Dedicated CLI wrapper | `/usr/local/bin/abricos-mango` (fallback `~/.local/bin/abricos-mango`) |
| Session-aware dispatcher | `/usr/local/bin/abricos` (fallback `~/.local/bin/abricos`) |
| MangoWM config | `~/.config/mango/cfg/abricos-quickshell.conf` |
| MangoWM theme sync | `~/.config/mango/cfg/abricos-theme.conf` |
| Shared greeter (optional) | `/usr/share/abricos-greeter`, `/etc/abricos-greeter`, `/var/lib/abricos-greeter` |

### Coexistence with `abricos-mango_stacking`

`abricos-mango` and `abricos-mango_stacking` can be installed side by side without clashing:
- Separate shell directories: `~/.config/quickshell/abricos-mango` and `~/.config/quickshell/abricos-mango_stacking`.
- Separate config files: `~/.config/abricos/mango/config.json` and `~/.config/abricos/mango_stacking/config.json` (existing `~/.config/abricos/config.json` or `~/.config/quickshell/abricos/config.json` is copied into `~/.config/abricos/mango/config.json` on first install without deleting the legacy file).
- Dedicated CLI wrappers (`abricos-mango` / `abricos-mango_stacking`) plus a shared session-aware `abricos` dispatcher that detects `ABRICOS_VARIANT`, compositor environment (`MANGO_QS_SOCKET`, `MANGO_INSTANCE_SIGNATURE`, `XDG_CURRENT_DESKTOP`), or running compositor process (`mango`, `mango_stacking`).
- Installing, updating, or starting `abricos-mango` only stops/restarts `~/.config/quickshell/abricos-mango` and never kills `abricos-mango_stacking`.
- Uninstalling `abricos-mango` keeps the shared `abricos` dispatcher, the shared cross-shell `greetd` greeter, and any packages listed in `abricos-mango_stacking`'s `.abricos-manifest` while `abricos-mango_stacking` remains installed.
- The optional **Abricos Login Manager (`greetd`)** is shared across both variants: it supports launching `mango` and `mango_stacking` sessions and pre-selects the session matching the variant that synced the theme.

## CLI Commands

Use `abricos-mango` directly, or `abricos` (dispatches to the active compositor variant, e.g. `abricos files`):

- `abricos-mango` / `abricos-mango -d` / `abricos-mango kill` / `abricos-mango log -f`
- `abricos-mango update` — pull latest from `mango` and reinstall in place
- `abricos-mango screenshot [region|copy|full|all|window|edit]`
- `abricos-mango config` / `abricos-mango files` / `abricos-mango export [file]` / `abricos-mango import <file>` (excludes pinned `dockApps` by default)
- `abricos-mango greeter [--disable]` / `abricos-mango greeter-preview`
- `abricos-mango uninstall [--keep-config] [--keep-packages] [-y]`
- `abricos-mango help`

## Default MangoWM Keybinds

All shell keybinds can be customized in **Bar Settings → System → Keybinds** and are included in `abricos-mango export` / `abricos-mango import`.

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
| `Super + Tab` / `Super + Shift + Tab` | Next / Previous Workspace |
| `Ctrl + Shift + 1..9` | Activate / launch pinned Dock App 1..9 |

## Requirements

Required runtime & core tools: `quickshell` (>= 0.3.0), `qt6-declarative`, `qt6-svg`, `xkeyboard-config`, `mmsg` (MangoWM), `systemd`, `udisks2`, `xdg-desktop-portal`, `xdg-desktop-portal-wlr`, `wireplumber` (or native PulseAudio `libpulse`), `pipewire-audio` / `pipewire-pulse`, a Wi-Fi daemon (`networkmanager` or `iwd`, auto-installed if absent), and `bluez` + `bluez-utils` (auto-installed if absent).

Optional tools: `wl-clipboard`, `libnotify`, `grim`, `slurp`, `hyprpicker`, `noto-fonts`, `fontconfig`, `cava`, `swaybg`, `curl`, `power-profiles-daemon` (laptops), `brightnessctl` (laptops), `upower` (laptops), `nvidia-utils` (NVIDIA GPUs).
