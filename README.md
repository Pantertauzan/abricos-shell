# abricos-shell

Full UI/UX rework of a **Quickshell (>= 0.3.0)** desktop shell for **MangoWM** (`mmsg`).

## Features

- **Attached Full-Width Top Bar** with curved drop-down drawers fused directly into the bar edge via inverse concave corners (zero overlap, seamless translucency):
  - **Left (Arch icon)** -> **Bar Settings** template drawer with horizontal icon+label sliding tabs (General, Theme, Layout, System).
  - **Center (Current window / Desktop)** -> **Start Menu** bento drawer using the mirrored tab order (`Dashboard | Wi-Fi | Sound | Bluetooth | Notifications | Display | Theme | Dock` + trailing Power button) and an integrated app search bar.
  - **Right (Status icons cluster)** -> **Quick Settings** Windows-11-style panel with split toggle tiles, inline drill-down subviews (Wi-Fi, Bluetooth, Audio, Clipboard), brightness/volume sliders, and screenshot trigger.
- **Image-4-Inspired Bento Dashboard** combining Weather, System Info, Vertical Clock, Compact Monday-first Calendar, Vertical CPU/RAM/GPU meters, and a tall Media card with rotating circular artwork, progress ring, and Cava visualizer.
- **Curved Bottom-Flush App Dock** supporting **Hidden** (`off`), **Smart** (`start` / empty desktop), and **Always** (`always`) visibility modes.
- **Automatic Daemon Detection & Installation**:
  - Automatically detects and works with **NetworkManager** (`nmcli`), **iwd** (`iwctl`), **wpa_supplicant** (`wpa_cli`, auto-discovering control socket directories), and **ConnMan** (`connmanctl`).
  - Automatically detects **BlueZ** (`bluetoothd`, `bluetooth.service`, `bluetoothctl`) and handles `rfkill` unblocking + A2DP/HFP pairing agent.
  - `install.sh` installs the missing Wi-Fi or Bluetooth daemon automatically if none is present on the system (without swapping or removing existing daemons).
- **Migrated Helpers & Subsystems**: Screenshots (`grim` + `slurp` + `hyprpicker`), RAM-only Clipboard history (`wl-clipboard`), Desktop Notifications, Level OSD, Draggable Desktop Widgets, Cursor Sync, MangoWM Border Sync, Wallpaper Switcher (`swaybg`), USB Auto-mount (`udisks2`), Single-file Config Export/Import, and standalone `greetd` Login Manager (`abricos greeter`).

## Install (Arch-based Linux)

```bash
git clone -b experimental https://github.com/Pantertauzan/abricos-shell.git
cd abricos-shell
bash install.sh
```

Useful installer flags:
- `bash install.sh --check` — inspect hardware, detected Wi-Fi/Bluetooth daemons, and dependencies without changing anything.
- `bash install.sh --required` — install required packages only (still ensures Wi-Fi & Bluetooth daemons if absent).
- `bash install.sh --deps-only` — install dependencies only without copying files.
- `bash install.sh --yes` — non-interactive install.
- `bash install.sh --greeter` — also configure the Abricos `greetd` login screen.

### Paths

| Item | Path |
| --- | --- |
| Shell files | `~/.config/quickshell/abricos` |
| User config (single shareable file) | `~/.config/abricos/config.json` |
| CLI wrapper | `/usr/local/bin/abricos` (fallback `~/.local/bin/abricos`) |
| MangoWM config | `~/.config/mango/cfg/abricos-quickshell.conf` |
| MangoWM theme sync | `~/.config/mango/cfg/abricos-theme.conf` |
| Greeter (optional) | `/usr/share/abricos-greeter`, `/var/lib/abricos-greeter` |

## CLI Commands

- `abricos` / `abricos -d` / `abricos kill` / `abricos log -f`
- `abricos update` — pull latest from `experimental` and reinstall in place
- `abricos screenshot [region|copy|full|all|window|edit]`
- `abricos config` / `abricos export [file]` / `abricos import <file>`
- `abricos greeter [--disable]` / `abricos greeter-preview`
- `abricos uninstall [--keep-config] [--keep-packages] [-y]`
- `abricos help`

## Default MangoWM Keybinds

| Keybind | Action |
| --- | --- |
| `Super` (tap) | Toggle Start Menu (Dashboard) |
| `Super + A` | Toggle Quick Settings |
| `Super + Esc` | Toggle Bar Settings |
| `Super + D` | Toggle App Launcher |
| `Super + V` | Toggle Clipboard History |
| `Super + H` | Toggle Notification Center |
| `Super + P` | Toggle Power Overlay |
| `Super + Shift + S` | Region Screenshot |
| `Super + Tab` / `Super + Shift + Tab` | Next / Previous Workspace |

## Requirements

Required runtime & core tools: `quickshell` (>= 0.3.0), `qt6-declarative`, `qt6-svg`, `xkeyboard-config`, `mmsg` (MangoWM), `systemd`, `udisks2`, `xdg-desktop-portal`, `xdg-desktop-portal-wlr`, `wireplumber` (or native PulseAudio `libpulse`), `pipewire-audio` / `pipewire-pulse`, a Wi-Fi daemon (`networkmanager` or `iwd`, auto-installed if absent), and `bluez` + `bluez-utils` (auto-installed if absent).

Optional tools: `wl-clipboard`, `libnotify`, `grim`, `slurp`, `hyprpicker`, `noto-fonts`, `fontconfig`, `cava`, `swaybg`, `curl`, `power-profiles-daemon` (laptops), `brightnessctl` (laptops), `upower` (laptops), `nvidia-utils` (NVIDIA GPUs).