# abricos-shell (`mango_stacking` branch)

A Quickshell desktop shell for **[mango_stacking](https://github.com/Pantertauzan/mango_stacking)** (stacking + tiling MangoWM fork) with attached curved drawers, a bento Start Menu dashboard, smart frameless app dock / bar taskbar, live border & SSD titlebar theme sync, draggable desktop widgets, RAM-only clipboard history, and an optional cross-shell `greetd` login manager.

## Features

- **Attached Full-Width Top / Bottom Bar** with solid curved drop-down drawers fused into the bar edge via inverse concave corners (zero overlap, no roll-up fadeaway, full no-animation mode):
  - **Left (Arch icon + Active Window + Tray)** -> **Bar Settings** drawer with horizontal icon+label sliding tabs (`General`, `Theme`, `Layout`, `Notifications`, `System`), including `Box Radius`, `Bar Box Radius`, `Box Padding`, `Ear Fillet`, `Animation Speed`, and customizable shell keybinds.
  - **Center (Workspaces / Taskbar)** -> **Start Menu** bento drawer (`Dashboard | Wi-Fi | Sound | Bluetooth | Notifications | Login | Theme | Dock` + trailing Power button) with an integrated app search bar and theme/wallpaper picker.
  - **Right (Clock & Status icons)** -> Clickable **Clock / Calendar** dropdown and **Quick Settings** panel with split toggle tiles, inline drill-down subviews (Wi-Fi, Bluetooth, Clipboard), expandable inline Audio Control under the volume slider, brightness/volume sliders, and screenshot trigger.
- **Live `mango_stacking` Border & SSD Titlebar Theme Sync** -> Syncs `focus_color`, `maximized_screen_color`, `border_color`, `urgent_color`, and server-side titlebar colors (`titlebar_bg_active`, `titlebar_bg_inactive`, `titlebar_fg_active`, `titlebar_fg_inactive`) directly into `~/.config/mango_conf/cfg/abricos-theme.conf` with live `inotify` / `mmsg` hot-reload (toggleable in **Bar Settings → Theme**).
- **Bento Dashboard** combining Weather + Clock/Date, System Info (fastfetch-style card), Compact Monday-first Calendar, Circular CPU/RAM/GPU gauges, and a 1-row Spotify card with Cava visualizer.
- **Smart Frameless App Dock / Bar Taskbar** supporting **Hidden** (`off`), **Smart** (`start` / empty desktop), and **Always** (`always`) visibility modes, plus **Island** or **In-Bar** placement. Clicking an icon focuses/unminimizes the running window (`Ctrl+Click` opens a new instance), and `Ctrl+Shift+1..9` activates or launches pinned apps by slot.
- **Automatic Daemon Detection & Installation**:
  - Automatically detects and works with **NetworkManager** (`nmcli`), **iwd** (`iwctl`), **wpa_supplicant** (`wpa_cli`), and **ConnMan** (`connmanctl`).
  - Automatically detects **BlueZ** (`bluetoothd`, `bluetooth.service`, `bluetoothctl`) and handles `rfkill` unblocking + A2DP/HFP pairing agent.
  - `install.sh` installs a missing Wi-Fi or Bluetooth daemon automatically if none is present (without replacing existing daemons).
- **Included Subsystems & Helpers**: Screenshots (`grim` + `slurp` + `hyprpicker`), RAM-only Clipboard history (text + images via `wl-clipboard`), Desktop Notifications, Level OSD, Draggable Desktop Widgets, `mango_stacking` Border & SSD Titlebar Sync, Wallpaper Switcher (`swaybg`), USB Auto-mount (`udisks2`), Single-file Config Export/Import (pinned `dockApps` stay local), and standalone cross-shell `greetd` Login Manager (`abricos-mango_stacking greeter`).

## Install (Arch-based Linux)

```bash
git clone -b mango_stacking https://github.com/Pantertauzan/abricos-shell.git
cd abricos-shell
bash install.sh
```

On install, Abricos writes its `mango_stacking` config to `~/.config/mango_conf/cfg/abricos-quickshell.conf` and `~/.config/mango_conf/cfg/abricos-theme.conf` (sourcing it from `~/.config/mango_conf/config.conf` — **never touching `~/.config/mango/`**). It configures `xwayland_persistence=0` for on-demand XWayland, layer rules for Abricos/Quickshell surfaces, and default `abricos-mango_stacking` keybinds.

Useful installer flags:
- `bash install.sh --check` — inspect hardware, detected Wi-Fi/Bluetooth daemons, and dependencies without changing anything.
- `bash install.sh --required` — install required packages only (still ensures Wi-Fi & Bluetooth daemons if absent).
- `bash install.sh --deps-only` — install dependencies only without copying files.
- `bash install.sh --yes` — non-interactive install.
- `bash install.sh --greeter` — also configure the cross-shell Abricos `greetd` login screen.

### Paths

| Item | Path |
| --- | --- |
| Shell files | `~/.config/quickshell/abricos-mango_stacking` |
| User config (single shareable file) | `~/.config/abricos/mango_stacking/config.json` |
| Dedicated CLI wrapper | `/usr/local/bin/abricos-mango_stacking` (fallback `~/.local/bin/abricos-mango_stacking`) |
| Session-aware dispatcher | `/usr/local/bin/abricos` (fallback `~/.local/bin/abricos`) |
| `mango_stacking` config | `~/.config/mango_conf/config.conf` |
| `mango_stacking` shell hooks | `~/.config/mango_conf/cfg/abricos-quickshell.conf` |
| `mango_stacking` theme sync | `~/.config/mango_conf/cfg/abricos-theme.conf` |
| Portal config | `~/.config/xdg-desktop-portal/mango-portals.conf` |
| Shared greeter (optional) | `/usr/share/abricos-greeter`, `/etc/abricos-greeter`, `/var/lib/abricos-greeter` |

### Coexistence with `abricos-mango` & `abricos-wayfire`

`abricos-mango_stacking`, `abricos-mango`, and `abricos-wayfire` can all be installed side by side without clashing:
- Separate shell directories: `~/.config/quickshell/abricos-mango_stacking`, `~/.config/quickshell/abricos-mango`, and `~/.config/quickshell/abricos-wayfire`.
- Separate config files: `~/.config/abricos/mango_stacking/config.json`, `~/.config/abricos/mango/config.json`, and `~/.config/abricos/wayfire/config.json`.
- Separate compositor config dirs: `~/.config/mango_conf/` vs `~/.config/mango/` vs `~/.config/wayfire/`.
- Dedicated CLI wrappers (`abricos-mango_stacking` / `abricos-mango` / `abricos-wayfire`) plus a shared session-aware `abricos` dispatcher that detects `ABRICOS_VARIANT`, compositor environment (`MANGO_QS_SOCKET`, `WAYFIRE_SOCKET`, `MANGO_INSTANCE_SIGNATURE`, `XDG_CURRENT_DESKTOP`), or running compositor process (`mango_stacking`, `mango`, `wayfire`).
- Installing, updating, or starting `abricos-mango_stacking` only stops/restarts `~/.config/quickshell/abricos-mango_stacking` and never kills sibling variants.
- Uninstalling `abricos-mango_stacking` keeps the shared `abricos` dispatcher, the shared cross-shell `greetd` greeter, and any packages listed in sibling `.abricos-manifest` files while another variant remains installed.
- The optional **Abricos Login Manager (`greetd`)** is shared across all variants: it discovers and launches `mango_stacking`, `mango`, and `wayfire` sessions and pre-selects the session matching whichever shell last synced it.

## CLI Commands

Use `abricos-mango_stacking` directly, or `abricos` (dispatches to the active compositor variant, e.g. `abricos files`):

- `abricos-mango_stacking` / `abricos-mango_stacking -d` / `abricos-mango_stacking kill` / `abricos-mango_stacking log -f`
- `abricos-mango_stacking update` — pull latest from `mango_stacking` and reinstall in place
- `abricos-mango_stacking screenshot [region|copy|full|all|window|edit]`
- `abricos-mango_stacking config` / `abricos-mango_stacking files` / `abricos-mango_stacking export [file]` / `abricos-mango_stacking import <file>` (excludes pinned `dockApps` by default)
- `abricos-mango_stacking greeter [--disable]` / `abricos-mango_stacking greeter-preview`
- `abricos-mango_stacking uninstall [--keep-config] [--keep-packages] [-y]`
- `abricos-mango_stacking help`

## Default `mango_stacking` Keybinds

All shell keybinds can be customized in **Bar Settings → System → Keybinds** and are included in `abricos-mango_stacking export` / `import`.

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

Required runtime & core tools: `quickshell` (>= 0.3.0), `qt6-declarative`, `qt6-svg`, `xkeyboard-config`, [`mango_stacking`](https://github.com/Pantertauzan/mango_stacking) + `mmsg`, `systemd`, `udisks2`, `xdg-desktop-portal`, `xdg-desktop-portal-wlr`, `wireplumber` (or native PulseAudio `libpulse`), `pipewire-audio` / `pipewire-pulse`, a Wi-Fi daemon (`networkmanager` or `iwd`, auto-installed if absent), and `bluez` + `bluez-utils` (auto-installed if absent).

Optional tools: `wl-clipboard`, `libnotify`, `grim`, `slurp`, `hyprpicker`, `noto-fonts`, `fontconfig`, `cava`, `swaybg`, `curl`, `power-profiles-daemon` (laptops), `brightnessctl` (laptops), `upower` (laptops), `nvidia-utils` (NVIDIA GPUs).
