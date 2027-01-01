# quicky-shell (`mango_stacking` branch)

A Quickshell desktop shell for **[mango_stacking](https://github.com/Pantertauzan/mango_stacking)** (stacking + tiling MangoWM fork) with an **Android 16 (Material 3 Expressive) + NothingOS** inspired UI, attached or floating drawers, a centered draggable **Quicky Settings** window, a bento Start Menu dashboard, smart frameless app dock / bar taskbar, live border & SSD titlebar theme sync, draggable desktop widgets, RAM-only clipboard history, laptop hardware controls, and an optional cross-shell `greetd` login manager.

## Features

- **Android 16 / Material 3 Expressive + NothingOS UI** with borderless tonal surfaces, pill controls, expressive vertical-bar sliders with cutout gaps, morphing switch thumbs, shape-morphing Quick Settings tiles, scalloped play/pause cookie buttons, and subtle NothingOS accent dots.
- **Attached or Floating Top / Bottom Bar** with full-width or island bar modes, plus connected curved drawers or floating drawers:
  - **Left (Arch icon + Workspaces when tiled + Tray + Active Window)** -> Centered draggable **Quicky Settings** window with left pill sidebar (`General`, `Theme`, `Layout`, `Notifications`, `System`), user profile header, geometry sliders (`Box Radius`, `Bar Box Radius`, `Drawer Radius`, `Box Padding`, `Ear Fillet`, `Animation Speed`), meeting corner style, and customizable shell keybinds.
  - **Center (Workspaces / Taskbar)** -> **Start Menu** bento drawer (`Dashboard`, `Notifications`, `Login`, `Theme`, `Apps` + trailing Power button) with pill tab bar, integrated app search, and theme/wallpaper picker.
  - **Right (Clock & Status icons)** -> Clickable **Clock / Calendar** dropdown and **Quick Settings** panel with shape-morphing tiles, inline drill-down subviews (Wi-Fi, Bluetooth, Clipboard), chunky bar sliders for **Screen Brightness**, **Keyboard Backlight**, and **Volume** (with inline expandable Audio Control), plus screenshot trigger.
- **Laptop Features & Desktop Auto-Skip**:
  - Live **battery icon + percentage** readout inside the Quick Settings bar trigger (UPower primary with `/sys/class/power_supply/BAT*` sysfs fallback).
  - **Screen & keyboard backlight** sliders in Quick Settings (plus `kbdBrightnessUp` / `kbdBrightnessDown` IPC and OSD support).
  - **`power-profiles-daemon`** Power Mode toggle (`Saver` / `Balanced` / `Performance`) — never installs TLP.
  - `install.sh` automatically detects laptops vs desktops and **completely skips all laptop packages and services on desktops** (overridable with `--laptop` / `--desktop`).
- **Live `mango_stacking` Border & SSD Titlebar Theme Sync** -> Syncs `focus_color`, `maximized_screen_color`, `border_color`, `urgent_color`, and server-side titlebar colors (`titlebar_bg_active`, `titlebar_bg_inactive`, `titlebar_fg_active`, `titlebar_fg_inactive`) directly into `~/.config/mango_conf/cfg/quicky-theme.conf` with live `inotify` / `mmsg` hot-reload (toggleable independently in **Quicky Settings → Theme**; disabling border sync sets `border_px=0`).
- **Bento Dashboard** combining Weather + Clock/Date, System Info (fastfetch-style card), Compact Monday-first Calendar with rounded-square today highlight, Circular CPU/RAM/GPU gauges, and a 1-row Spotify card with album-art scrim, scalloped play button, and Cava visualizer.
- **Smart Frameless App Dock / Bar Taskbar** supporting **Hidden** (`off`), **Smart** (`start` / empty desktop), and **Always** (`always`) visibility modes, plus **Island** or **In-Bar** placement. Clicking an icon focuses/unminimizes the running window (`Ctrl+Click` opens a new instance), and `Ctrl+Shift+1..9` (`Super+1..9` in stacking layout) activates or launches pinned apps by slot.
- **Automatic Daemon Detection & Installation**:
  - Automatically detects and works with **NetworkManager** (`nmcli`), **iwd** (`iwctl`), **wpa_supplicant** (`wpa_cli`), and **ConnMan** (`connmanctl`).
  - Automatically detects **BlueZ** (`bluetoothd`, `bluetooth.service`, `bluetoothctl`) and handles `rfkill` unblocking + A2DP/HFP pairing agent.
  - `install.sh` installs a missing Wi-Fi or Bluetooth daemon automatically if none is present (without replacing existing daemons).
- **Included Subsystems & Helpers**: Screenshots (`grim` + `slurp` + `hyprpicker`), RAM-only Clipboard history (text + images via `wl-clipboard`), Desktop Notifications, Level OSD, Draggable Desktop Widgets, `mango_stacking` Border & SSD Titlebar Sync, Wallpaper Switcher (`swaybg`), USB Auto-mount (`udisks2`), Single-file Config Export/Import (pinned `dockApps` stay local), and standalone cross-shell `greetd` Login Manager (`quicky-mango_stacking greeter`).

## Install (Arch-based Linux)

```bash
git clone -b mango_stacking https://github.com/Pantertauzan/quicky-shell.git
cd quicky-shell
bash install.sh
```

On install, Quicky writes its `mango_stacking` config to `~/.config/mango_conf/cfg/quicky-quickshell.conf` and `~/.config/mango_conf/cfg/quicky-theme.conf` (sourcing it from `~/.config/mango_conf/config.conf` — **never touching `~/.config/mango/`**). It configures `xwayland_persistence=0` for on-demand XWayland, layer rules for Quicky/Quickshell surfaces, and default `quicky-mango_stacking` keybinds.

Useful installer flags:
- `bash install.sh --check` — inspect hardware, detected Wi-Fi/Bluetooth daemons, and dependencies without changing anything.
- `bash install.sh --laptop` / `bash install.sh --desktop` — force laptop or desktop mode (default: auto-detected; desktop skips `power-profiles-daemon`, `brightnessctl`, and `upower`).
- `bash install.sh --required` — install required packages only (still ensures Wi-Fi & Bluetooth daemons if absent, plus laptop essentials on laptops).
- `bash install.sh --deps-only` — install dependencies only without copying files.
- `bash install.sh --yes` — non-interactive install.
- `bash install.sh --greeter` — also configure the cross-shell Quicky `greetd` login screen.

### Paths

| Item | Path |
| --- | --- |
| Shell files | `~/.config/quickshell/quicky-mango_stacking` |
| User config (single shareable file) | `~/.config/quicky/mango_stacking/config.json` |
| Dedicated CLI wrapper | `/usr/local/bin/quicky-mango_stacking` (fallback `~/.local/bin/quicky-mango_stacking`) |
| Session-aware dispatcher | `/usr/local/bin/quicky` (fallback `~/.local/bin/quicky`) |
| `mango_stacking` config | `~/.config/mango_conf/config.conf` |
| `mango_stacking` shell hooks | `~/.config/mango_conf/cfg/quicky-quickshell.conf` |
| `mango_stacking` theme sync | `~/.config/mango_conf/cfg/quicky-theme.conf` |
| Portal config | `~/.config/xdg-desktop-portal/mango-portals.conf` |
| Shared greeter (optional) | `/usr/share/quicky-greeter`, `/etc/quicky-greeter`, `/var/lib/quicky-greeter` |

### Coexistence with `quicky-mango`

`quicky-mango_stacking` and `quicky-mango` can be installed side by side without clashing:
- Separate shell directories: `~/.config/quickshell/quicky-mango_stacking` and `~/.config/quickshell/quicky-mango`.
- Separate config files: `~/.config/quicky/mango_stacking/config.json` and `~/.config/quicky/mango/config.json`.
- Separate compositor config dirs: `~/.config/mango_conf/` vs `~/.config/mango/`.
- Dedicated CLI wrappers (`quicky-mango_stacking` / `quicky-mango`) plus a shared session-aware `quicky` dispatcher that detects `QUICKY_VARIANT`, compositor environment (`MANGO_QS_SOCKET`, `MANGO_INSTANCE_SIGNATURE`, `XDG_CURRENT_DESKTOP`), or running compositor process (`mango_stacking`, `mango`).
- Installing, updating, or starting `quicky-mango_stacking` only stops/restarts `~/.config/quickshell/quicky-mango_stacking` and never kills `quicky-mango`.
- Uninstalling `quicky-mango_stacking` keeps the shared `quicky` dispatcher, the shared cross-shell `greetd` greeter, and any packages listed in `quicky-mango`'s `.quicky-manifest` while `quicky-mango` remains installed.
- The optional **Quicky Login Manager (`greetd`)** is shared across both variants: it discovers and launches `mango_stacking` and `mango` sessions and pre-selects the session matching whichever shell last synced it.

## CLI Commands

Use `quicky-mango_stacking` directly, or `quicky` (dispatches to the active compositor variant, e.g. `quicky files`):

- `quicky-mango_stacking` / `quicky-mango_stacking -d` / `quicky-mango_stacking kill` / `quicky-mango_stacking log -f`
- `quicky-mango_stacking update` — pull latest from `mango_stacking` and reinstall in place
- `quicky-mango_stacking screenshot [region|copy|full|all|window|edit]`
- `quicky-mango_stacking config` / `quicky-mango_stacking files` / `quicky-mango_stacking export [file]` / `quicky-mango_stacking import <file>` (excludes pinned `dockApps` by default)
- `quicky-mango_stacking greeter [--disable]` / `quicky-mango_stacking greeter-preview`
- `quicky-mango_stacking uninstall [--keep-config] [--keep-packages] [-y]`
- `quicky-mango_stacking help`

## Default `mango_stacking` Keybinds

All shell keybinds can be customized in **Bar Settings → System → Keybinds** and are included in `quicky-mango_stacking export` / `import`.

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
