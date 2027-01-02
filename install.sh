#!/usr/bin/env bash
# Quicky (Quickshell bar for mango_stacking) — interactive installer for Arch-based systems.
#
# What it does:
#   1. Scans system hardware and checks required/optional dependencies (already-installed
#      packages are ignored; laptop-only & NVIDIA-only tools are auto-skipped when not needed).
#   2. Explains every change it will make and asks for your confirmation before installing
#      missing packages or modifying files.
#   3. Installs into ~/.config/quickshell/quicky-mango_stacking (preserving config.json & custom themes),
#      adds `quicky-mango_stacking` + session-aware `quicky` launcher to PATH, configures
#      ~/.config/mango_conf autostart/keybinds/theme sync (never touching ~/.config/mango), and cleans up.
#
# RULE: when a feature starts using a new program, add a line to DEPS (and to README "Requirements").
#
# Usage:
#   bash install.sh                 interactive install (review plan, confirm deps + files)
#   bash install.sh --keep-source   keep the downloaded source folder after installing
#   bash install.sh --required      only REQUIRED packages (skip optional ones)
#   bash install.sh --deps-only     check & install dependencies only, do not copy files
#   bash install.sh --check         report system/dependencies & plan only, change nothing
#   bash install.sh --rebuild       rebuild quickshell (fixes "built against Qt x but system has Qt y")
#   bash install.sh --laptop        force laptop mode   (default: auto-detected from battery/chassis)
#   bash install.sh --desktop       force desktop mode  (skips power-profiles-daemon, brightnessctl, upower)
#   bash install.sh -y, --yes       non-interactive: auto-accept missing deps and installation
#   bash install.sh --update        update mode (used by `quicky-mango_stacking update`; skips file re-confirm)
#   bash install.sh --greeter       also set up Quicky Login Manager (greetd) non-interactively
#   bash install.sh --no-color      disable ANSI colors
#   INSTALL_DIR=/other/path bash install.sh     install somewhere else

set -eEuo pipefail

# ── Globals & cleanup traps ─────────────────────────────────────
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CURRENT_USER="${USER:-$(id -un)}"
CFG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
VARIANT="mango_stacking"
CLI_NAME="quicky-mango_stacking"
INSTALL_DIR="${INSTALL_DIR:-$CFG_HOME/quickshell/quicky-mango_stacking}"
USER_CFG_FILE="${QUICKY_CONFIG:-$CFG_HOME/quicky/mango_stacking/config.json}"
BIN_DIR="${BIN_DIR:-/usr/local/bin}"
MARKER=".quicky-shell"      # marks a folder created by this installer

# Normalize trailing slashes (without turning "/" into "").
[[ "$INSTALL_DIR" != "/" ]] && INSTALL_DIR="${INSTALL_DIR%/}"
[[ "$BIN_DIR" != "/" ]] && BIN_DIR="${BIN_DIR%/}"

tmp_bin=""
tmp_disp=""
stage_dir=""
tmp_cfg=""
tmp_mango=""

cleanup() {
  [[ -n "$tmp_bin" ]] && rm -f "$tmp_bin" 2>/dev/null || true
  [[ -n "$tmp_disp" ]] && rm -f "$tmp_disp" 2>/dev/null || true
  [[ -n "$stage_dir" ]] && rm -rf "$stage_dir" 2>/dev/null || true
  [[ -n "$tmp_cfg" ]] && rm -f "$tmp_cfg" 2>/dev/null || true
  [[ -n "$tmp_mango" ]] && rm -f "$tmp_mango" 2>/dev/null || true
}

on_err() {
  local rc=$?
  local line="${BASH_LINENO[0]:-?}"
  local cmd="${BASH_COMMAND:-unknown}"
  trap - ERR
  printf '\n%s[ERROR]%s Installer failed at line %s (exit code %d): %s\n' \
    "${C_RED:-}${C_BOLD:-}" "${C_RESET:-}" "$line" "$rc" "$cmd" >&2
  printf '%sHint:%s Check the error above, then re-run install.sh (or run with --check).\n' \
    "${C_DIM:-}" "${C_RESET:-}" >&2
  exit "$rc"
}

on_interrupt() {
  trap - ERR INT TERM
  printf '\n%sInstallation cancelled by user.%s\n' "${C_YELLOW:-}${C_BOLD:-}" "${C_RESET:-}" >&2
  exit 130
}

trap cleanup EXIT
trap on_err ERR
trap on_interrupt INT TERM

# ── CLI flags ───────────────────────────────────────────────────
MODE="install"       # install | check | rebuild
WITH_OPT=1
COPY_FILES=1
KEEP_SRC=0
YES=0
UPDATE_MODE=0
INSTALL_GREETER=0
USE_COLOR=1
IS_LAPTOP=""         # "" = auto-detect, 1 = laptop, 0 = desktop

for arg in "$@"; do
  case "$arg" in
    --check) MODE="check" ;;
    --required) WITH_OPT=0 ;;
    --all) WITH_OPT=1 ;;
    --deps-only) COPY_FILES=0 ;;
    --keep-source) KEEP_SRC=1 ;;
    --restart) ;; # accepted for compatibility with older quicky wrappers (graphical sessions always restart)
    --rebuild) MODE="rebuild" ;;
    --laptop) IS_LAPTOP=1 ;;
    --desktop) IS_LAPTOP=0 ;;
    -y|--yes) YES=1 ;;
    --update) UPDATE_MODE=1 ;;
    --greeter) INSTALL_GREETER=1 ;;
    --no-color) USE_COLOR=0 ;;
    -h|--help) sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) printf 'Unknown option: %s\nRun with --help to see available options.\n' "$arg" >&2; exit 2 ;;
  esac
done

# ── Styling & decoration helpers ────────────────────────────────
C_RESET="" C_BOLD="" C_DIM="" C_RED="" C_GREEN="" C_YELLOW="" C_CYAN="" C_MAGENTA=""
if (( USE_COLOR )) && [[ -t 1 && -z "${NO_COLOR:-}" && "${TERM:-}" != "dumb" ]]; then
  C_RESET=$'\033[0m'
  C_BOLD=$'\033[1m'
  C_DIM=$'\033[2m'
  C_RED=$'\033[31m'
  C_GREEN=$'\033[32m'
  C_YELLOW=$'\033[33m'
  C_MAGENTA=$'\033[35m'
  C_CYAN=$'\033[36m'
fi

if [[ "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" =~ [Uu][Tt][Ff]-?8 ]]; then
  BOX_TL="╭" BOX_TR="╮" BOX_BL="╰" BOX_BR="╯" BOX_H="─" BOX_V="│"
  SYM_OK="✓" SYM_ERR="✗" SYM_OPT="○" SYM_SKIP="–" SYM_WARN="!" SYM_ARROW="▸" SYM_BULLET="•"
  SYM_GAP="   "
else
  BOX_TL="+" BOX_TR="+" BOX_BL="+" BOX_BR="+" BOX_H="-" BOX_V="|"
  SYM_OK="OK" SYM_ERR="!!" SYM_OPT="--" SYM_SKIP=".." SYM_WARN="! " SYM_ARROW=">" SYM_BULLET="*"
  SYM_GAP="  "
fi

hr_line() {
  local w="${1:-64}" out=""
  printf -v out '%*s' "$w" ''
  printf '%s' "${out// /$BOX_H}"
}

box_line() {
  local border_color="$1" text_color="$2" text="$3" inner="${4:-64}"
  local pad=$(( inner - 2 - ${#text} ))
  (( pad < 0 )) && pad=0
  printf '%s%s%s  %s%s%s%*s%s%s%s\n' \
    "$border_color" "$BOX_V" "$C_RESET" \
    "$text_color" "$text" "$C_RESET" \
    "$pad" "" \
    "$border_color" "$BOX_V" "$C_RESET"
}

print_banner() {
  local title="$1" subtitle="$2"
  local inner=64 rule
  rule="$(hr_line "$inner")"
  echo
  printf '%s%s%s%s%s\n' "$C_CYAN" "$BOX_TL" "$rule" "$BOX_TR" "$C_RESET"
  box_line "$C_CYAN" "$C_BOLD" "$title" "$inner"
  box_line "$C_CYAN" "$C_DIM" "$subtitle" "$inner"
  printf '%s%s%s%s%s\n' "$C_CYAN" "$BOX_BL" "$rule" "$BOX_BR" "$C_RESET"
  echo
}

section() {
  local step="$1" title="$2"
  local prefix=" [${step}] ${title} "
  local rem=$(( 72 - ${#prefix} ))
  (( rem < 4 )) && rem=4
  echo
  printf '%s%s%s%s%s%s\n' "$C_CYAN" "$C_BOLD" "$prefix" "$C_RESET$C_DIM" "$(hr_line "$rem")" "$C_RESET"
}

info()    { printf '  %s%s%s %s\n' "$C_CYAN" "$SYM_ARROW" "$C_RESET" "$*"; }
ok_msg()  { printf '  %s%s%s %s\n' "$C_GREEN" "$SYM_OK" "$C_RESET" "$*"; }
warn()    { printf '  %s%s Warning:%s %s\n' "$C_YELLOW$C_BOLD" "$SYM_WARN" "$C_RESET" "$*" >&2; }
err_msg() { printf '  %s%s Error:%s %s\n' "$C_RED$C_BOLD" "$SYM_ERR" "$C_RESET" "$*" >&2; }

die() {
  trap - ERR
  err_msg "$*"
  exit 1
}

trim() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "$s"
}

ask_yn() {
  local prompt="$1" default="${2:-n}" hint ans=""
  if [[ "$default" == "y" ]]; then hint="[Y/n]"; else hint="[y/N]"; fi
  while true; do
    if ! IFS= read -r -p "  ${C_BOLD}${SYM_ARROW}${C_RESET} ${prompt} ${C_DIM}${hint}${C_RESET} " ans; then
      echo
      [[ "$default" == "y" ]]
      return $?
    fi
    ans="$(trim "$ans")"
    if [[ -z "$ans" ]]; then
      [[ "$default" == "y" ]]
      return $?
    fi
    case "${ans,,}" in
      y|yes) return 0 ;;
      n|no)  return 1 ;;
      *)     warn "Please type 'y' (yes) or 'n' (no)." ;;
    esac
  done
}

ensure_trailing_newline() {
  local f="$1"
  if [[ -s "$f" ]]; then
    local last
    last="$(tail -c 1 "$f" | wc -l)"
    if [[ "$last" -eq 0 ]]; then
      printf '\n' >>"$f"
    fi
  fi
}

# ── Dependencies list ───────────────────────────────────────────
# kind | command to look for | package | what it is used for
# kind: req = required, pw = required when using PipeWire, opt = optional,
#       lap = laptop-only (skipped on desktops), nv = NVIDIA GPU only,
#       net_nm / net_iwd = auto-selected Wi-Fi daemon when none is active,
#       alt = optional fallback when native PulseAudio (without PipeWire) is used
# command "-" = check the package itself instead of a command
DEPS=(
  "req|qs|quickshell|the shell runtime (>= 0.3.0)"
  "req|-|qt6-declarative|QML engine"
  "req|-|qt6-svg|SVG icons"
  "req|-|xkeyboard-config|keyboard layouts (us, ro, ru ...; enable them in mango_conf xkb_rules_layout)"
  "req|mango_stacking|-|mango_stacking compositor (https://github.com/Pantertauzan/mango_stacking)"
  "req|mmsg|-|mango_stacking IPC: tags, window title, layouts, logout (installed with mango_stacking)"
  "req|loginctl|systemd|lock session"
  "req|systemctl|systemd|suspend / reboot / shutdown"
  "req|udisksctl|udisks2|automatic USB storage mounting (udisks2 daemon)"
  "req|-|xdg-desktop-portal|XDG desktop portal service (screensharing for Discord & browsers; kept on uninstall)"
  "req|-|xdg-desktop-portal-wlr|wlroots screen capture portal for mango_stacking (Discord / OBS screensharing; kept on uninstall)"
  "req|wpctl|wireplumber|volume + mic control on PipeWire"
  "pw|-|pipewire-audio|PipeWire BlueZ5 SPA audio plugin (required for Bluetooth audio outputs)"
  "pw|pactl|pipewire-pulse|PipeWire PulseAudio layer + per-application audio controls"
  "alt|pactl|libpulse|volume + mic control on native PulseAudio (fallback for wpctl)"
  "alt|-|pulseaudio-bluetooth|Bluetooth audio module on native PulseAudio"
  "net_nm|nmcli|networkmanager|Wi-Fi + Ethernet daemon (auto-selected when no Wi-Fi daemon is active)"
  "net_iwd|iwctl|iwd|Wi-Fi daemon alongside systemd-networkd / dhcpcd"
  "lap|powerprofilesctl|power-profiles-daemon|laptop power profiles (Power Saver / Balanced / Performance)"
  "lap|brightnessctl|brightnessctl|screen & keyboard backlight sliders in Quick Settings (laptops)"
  "lap|upower|upower|laptop battery icon & charge readout (UPower daemon over DBus)"
  "nv|nvidia-smi|nvidia-utils|GPU usage badge (NVIDIA)"
  "opt|wl-paste|wl-clipboard|RAM-only clipboard manager + screenshot copy (text + images)"
  "opt|notify-send|libnotify|screenshot notifications + \"Send a test notification\" button"
  "opt|grim|grim|screenshots (quicky-mango_stacking screenshot)"
  "opt|slurp|slurp|region selection for screenshots (quicky-mango_stacking screenshot)"
  "opt|hyprpicker|hyprpicker|freeze screen during region screenshot (official Arch extra alternative to wayfreeze)"
  "bt|-|bluez|Bluetooth daemon over DBus (auto-installed if absent; needs bluetooth.service)"
  "bt|bluetoothctl|bluez-utils|Bluetooth pairing & A2DP audio profile agent (auto-installed if absent)"
  "opt|-|noto-fonts|default font (Noto Sans)"
  "opt|fc-list|fontconfig|font list in Settings -> Size (hides bitmap and non-Latin fonts)"
  "opt|cava|cava|audio visualizer in the Spotify popup & widget"
  "opt|swaybg|swaybg|desktop wallpaper switcher in the Start Menu Theme tab"
  "opt|curl|curl|weather forecast (Calendar) + quicky-mango_stacking update"
)

# ── Preflight checks ────────────────────────────────────────────
if (( EUID == 0 )); then
  die "Do not run this as root: it installs into your home directory and uses sudo only when needed."
fi

if [[ -z "$INSTALL_DIR" || "$INSTALL_DIR" == "/" ]]; then
  die "Invalid INSTALL_DIR: '$INSTALL_DIR'."
fi

# Verify basic POSIX/coreutils commands exist before doing anything.
for core_cmd in tar mktemp install find grep sed awk; do
  if ! command -v "$core_cmd" >/dev/null 2>&1; then
    die "Required core utility '$core_cmd' was not found on PATH."
  fi
done

# Arch, CachyOS, EndeavourOS, Manjaro ... (anything with pacman).
if ! command -v pacman >/dev/null 2>&1; then
  err_msg "This installer supports Arch-based systems (Arch, CachyOS, ...) only: 'pacman' not found."
  info "Install the packages listed in DEPS manually, then copy this folder to $INSTALL_DIR."
  exit 1
fi

# Guard against running a stray copy of install.sh outside the actual quicky-shell tree.
if [[ "$MODE" != "rebuild" ]] && (( COPY_FILES )); then
  if [[ ! -f "$SRC/shell.qml" || ! -d "$SRC/bar" || ! -d "$SRC/services" ]]; then
    die "Source directory '$SRC' does not look like quicky-shell (missing shell.qml / bar / services)."
  fi
fi

# AUR helper if present (quickshell may come from the AUR), else plain pacman.
PM_NAME=""
if command -v paru >/dev/null 2>&1; then
  PM=(paru -S --needed)
  PM_NAME="paru"
elif command -v yay >/dev/null 2>&1; then
  PM=(yay -S --needed)
  PM_NAME="yay"
else
  PM=(sudo pacman -S --needed)
  PM_NAME="pacman"
fi
(( YES )) && PM+=(--noconfirm)

rebuild_quickshell() {
  local pkg
  pkg="$(pacman -Qqo "$(command -v qs 2>/dev/null || true)" 2>/dev/null || echo quickshell)"
  if pacman -Qm "$pkg" >/dev/null 2>&1; then
    if command -v paru >/dev/null 2>&1; then
      info "Rebuilding AUR package '$pkg' via paru..."
      paru -S --rebuild "$pkg"
    elif command -v yay >/dev/null 2>&1; then
      info "Rebuilding AUR package '$pkg' via yay..."
      yay -S --rebuild --answerclean All "$pkg"
    else
      die "Need 'paru' or 'yay' to rebuild AUR package '$pkg'."
    fi
  else
    command -v git >/dev/null 2>&1 || die "'git' is required to clone Arch's quickshell PKGBUILD."
    command -v makepkg >/dev/null 2>&1 || die "'makepkg' (base-devel) is required to build quickshell from source."
    info "Building '$pkg' from Arch PKGBUILD against your current Qt..."
    (
      tmp="$(mktemp -d)"
      trap 'rm -rf "$tmp"' EXIT INT TERM
      git clone --depth 1 https://gitlab.archlinux.org/archlinux/packaging/packages/quickshell.git "$tmp/quickshell"
      cd "$tmp/quickshell"
      makepkg -si --needed
    )
  fi
}

if [[ "$MODE" == "rebuild" ]]; then
  print_banner "Quicky  -  Quickshell Rebuild" "Rebuilding quickshell against your current Qt libraries"
  rebuild_quickshell
  ok_msg "Quickshell rebuild finished."
  exit 0
fi

# ── Package cache & hardware detection ──────────────────────────
declare -A INSTALLED_PKGS=()
refresh_pkg_cache() {
  local p
  INSTALLED_PKGS=()
  while IFS= read -r p; do
    if [[ -n "$p" ]]; then
      INSTALLED_PKGS["$p"]=1
    fi
  done < <(pacman -Qq 2>/dev/null || true)
}

# Checks exact installed name first (0 forks), then falls back to pacman virtual provides (-T).
have_pkg() {
  [[ -n "${INSTALLED_PKGS[$1]+x}" ]] && return 0
  pacman -T "$1" >/dev/null 2>&1
}
refresh_pkg_cache

# Pure-shell hardware detection (zero subprocess forks).
# Portable DMI chassis types: 8 portable, 9 laptop, 10 notebook, 14 sub-notebook, 30-32 tablet/convertible.
detect_laptop() {
  local ps val=""
  for ps in /sys/class/power_supply/*; do
    [[ -r "$ps/type" ]] || continue
    read -r val < "$ps/type" 2>/dev/null || continue
    [[ "$val" == "Battery" ]] || continue
    if [[ -r "$ps/scope" ]]; then
      read -r val < "$ps/scope" 2>/dev/null || val=""
      [[ "$val" == "Device" ]] && continue   # wireless mouse / headset battery
    fi
    return 0
  done
  if [[ -r /sys/class/dmi/id/chassis_type ]]; then
    read -r val < /sys/class/dmi/id/chassis_type 2>/dev/null || val=""
    case "$val" in 8|9|10|14|30|31|32) return 0 ;; esac
  fi
  return 1
}

detect_nvidia() {
  local f val=""
  for f in /sys/bus/pci/devices/*/vendor; do
    [[ -r "$f" ]] || continue
    read -r val < "$f" 2>/dev/null || continue
    [[ "$val" == "0x10de" ]] && return 0
  done
  return 1
}

if [[ -z "$IS_LAPTOP" ]]; then
  if detect_laptop; then IS_LAPTOP=1; else IS_LAPTOP=0; fi
  how="auto-detected"
else
  how="forced"
fi
if detect_nvidia; then HAS_NVIDIA=1; else HAS_NVIDIA=0; fi
if command -v wpctl >/dev/null 2>&1; then HAS_WPCTL=1; else HAS_WPCTL=0; fi
if command -v pactl >/dev/null 2>&1; then HAS_PACTL=1; else HAS_PACTL=0; fi
NATIVE_PA_ONLY=0
if (( HAS_PACTL && ! HAS_WPCTL )) && ! have_pkg pipewire; then
  NATIVE_PA_ONLY=1
fi

# Detect active/enabled Wi-Fi & network daemons so Quicky works alongside the existing stack.
svc_on() {
  [[ -d /run/systemd/system ]] && command -v systemctl >/dev/null 2>&1 || return 1
  systemctl is-active --quiet "$1" 2>/dev/null || systemctl is-enabled --quiet "$1" 2>/dev/null
}
NET_NM=0; NET_IWD=0; NET_WPA=0; NET_NETD=0; NET_DHCP=0; NET_CONNMAN=0; NET_NM_IWD=0
svc_on NetworkManager && NET_NM=1
if (( ! NET_NM )) && command -v nmcli >/dev/null 2>&1 \
   && [[ "$(nmcli -t -f RUNNING general 2>/dev/null || true)" == "running" ]]; then
  NET_NM=1
fi
svc_on iwd && NET_IWD=1
svc_on wpa_supplicant && NET_WPA=1
if (( ! NET_WPA )) && [[ -d /run/systemd/system ]] && command -v systemctl >/dev/null 2>&1; then
  if systemctl list-units --type=service --state=active,activating --no-legend 'wpa_supplicant@*' 2>/dev/null | grep -q 'wpa_supplicant@'; then
    NET_WPA=1
  fi
fi
if (( ! NET_WPA )) && compgen -G '/etc/systemd/system/multi-user.target.wants/wpa_supplicant@*.service' >/dev/null 2>&1; then
  NET_WPA=1
fi
svc_on systemd-networkd && NET_NETD=1
svc_on dhcpcd && NET_DHCP=1
svc_on connman && NET_CONNMAN=1
if (( NET_NM )) && grep -Eiq '^[[:space:]]*wifi\.backend[[:space:]]*=[[:space:]]*iwd([[:space:]]|$)' \
     /etc/NetworkManager/NetworkManager.conf /etc/NetworkManager/conf.d/*.conf 2>/dev/null; then
  NET_NM_IWD=1
fi

# WIFI_DAEMON_NAME is non-empty ONLY when an actual 802.11 Wi-Fi daemon is active/enabled.
# systemd-networkd and dhcpcd handle IP/DHCP only; if one of them is active without a Wi-Fi daemon,
# select `iwd` so Wi-Fi scanning works natively alongside systemd-networkd / dhcpcd without conflicts.
WIFI_DAEMON_NAME=""
if (( NET_NM && NET_NM_IWD )); then WIFI_DAEMON_NAME="NetworkManager (iwd backend)"
elif (( NET_NM )); then WIFI_DAEMON_NAME="NetworkManager"
elif (( NET_IWD )); then WIFI_DAEMON_NAME="iwd"
elif (( NET_WPA )); then WIFI_DAEMON_NAME="wpa_supplicant"
elif (( NET_CONNMAN )); then WIFI_DAEMON_NAME="connman"
fi

WIFI_TARGET="keep"
if [[ -z "$WIFI_DAEMON_NAME" ]]; then
  if (( NET_NETD || NET_DHCP )); then
    WIFI_TARGET="iwd"
  elif have_pkg iwd && ! have_pkg networkmanager; then
    WIFI_TARGET="iwd"
  else
    WIFI_TARGET="networkmanager"
  fi
fi


# Auto-detect Bluetooth daemon binary, unit path, and service status.
BT_DAEMON_BIN=""
for _bt_cand in /usr/lib/bluetooth/bluetoothd /usr/libexec/bluetooth/bluetoothd /usr/sbin/bluetoothd /usr/bin/bluetoothd; do
  if [[ -x "$_bt_cand" ]]; then BT_DAEMON_BIN="$_bt_cand"; break; fi
done
[[ -z "$BT_DAEMON_BIN" ]] && command -v bluetoothd >/dev/null 2>&1 && BT_DAEMON_BIN="$(command -v bluetoothd)"
BT_UNIT_PATH=""
BT_ACTIVE=0
if [[ -d /run/systemd/system ]] && command -v systemctl >/dev/null 2>&1; then
  BT_UNIT_PATH="$(systemctl show -p FragmentPath --value bluetooth.service 2>/dev/null || true)"
  systemctl is-active --quiet bluetooth.service 2>/dev/null && BT_ACTIVE=1
fi
(( ! BT_ACTIVE )) && command -v pgrep >/dev/null 2>&1 && pgrep -x bluetoothd >/dev/null 2>&1 && BT_ACTIVE=1
BT_LABEL="not detected (will install bluez + bluez-utils)"
if [[ -n "$BT_DAEMON_BIN" ]]; then
  BT_LABEL="BlueZ ($BT_DAEMON_BIN, $( (( BT_ACTIVE )) && echo 'active' || echo 'inactive' ))"
elif [[ -n "$BT_UNIT_PATH" ]]; then
  BT_LABEL="BlueZ ($BT_UNIT_PATH, $( (( BT_ACTIVE )) && echo 'active' || echo 'inactive' ))"
fi

# Capture detected Wi-Fi daemon binary path for summary output.
WIFI_DAEMON_PATH=""
case "$WIFI_DAEMON_NAME" in
  NetworkManager*) WIFI_DAEMON_PATH="$(command -v NetworkManager 2>/dev/null || command -v nmcli 2>/dev/null || true)" ;;
  iwd)             for _wc in /usr/lib/iwd/iwd /usr/libexec/iwd /usr/sbin/iwd; do [[ -x "$_wc" ]] && { WIFI_DAEMON_PATH="$_wc"; break; }; done; [[ -z "$WIFI_DAEMON_PATH" ]] && WIFI_DAEMON_PATH="$(command -v iwctl 2>/dev/null || true)" ;;
  wpa_supplicant)  WIFI_DAEMON_PATH="$(command -v wpa_supplicant 2>/dev/null || command -v wpa_cli 2>/dev/null || true)" ;;
  connman)         WIFI_DAEMON_PATH="$(command -v connmand 2>/dev/null || command -v connmanctl 2>/dev/null || true)" ;;
esac

IP_STACK_NOTE=""
if (( NET_NETD )); then IP_STACK_NOTE="systemd-networkd"
elif (( NET_DHCP )); then IP_STACK_NOTE="dhcpcd"
fi

old_root="$CFG_HOME/quickshell"
real_old="$(readlink -f "$old_root" 2>/dev/null || echo "$old_root")"
real_dst="$(readlink -f "$INSTALL_DIR" 2>/dev/null || echo "$INSTALL_DIR")"
real_src="$(readlink -f "$SRC" 2>/dev/null || echo "$SRC")"

mango_dir="$CFG_HOME/mango_conf"
mango_cfg_dir="$mango_dir/cfg"
mango_quicky="$mango_cfg_dir/quicky-quickshell.conf"
mango_theme="$mango_cfg_dir/quicky-theme.conf"
mango_main="$mango_dir/config.conf"

is_safe_to_remove_src() {
  local real_home real_dir
  real_home="$(readlink -f "$HOME" 2>/dev/null || echo "$HOME")"
  [[ -n "$real_src" && "$real_src" != "/" && "$real_src" != "$real_home" ]] || return 1
  [[ "$real_src" != "$real_dst" && "$real_dst" != "$real_src"/* ]] || return 1
  for real_dir in "$real_home/Downloads" "$real_home/Desktop" "$real_home/Documents" \
                  "$real_home/.config" "$CFG_HOME" "/tmp" "/var/tmp"; do
    [[ "$real_src" == "$(readlink -f "$real_dir" 2>/dev/null || echo "$real_dir")" ]] && return 1
  done
  [[ -f "$SRC/shell.qml" && -d "$SRC/bar" && -d "$SRC/services" ]] || return 1
  # Never delete a git checkout that has local edits or untracked work.
  if [[ -d "$SRC/.git" ]] && command -v git >/dev/null 2>&1; then
    [[ -z "$(git -C "$SRC" status --porcelain 2>/dev/null || true)" ]] || return 1
  fi
  return 0
}

will_remove_src=0
if (( COPY_FILES && ! KEEP_SRC )) && is_safe_to_remove_src; then
  will_remove_src=1
fi

# ── Banner & system overview ────────────────────────────────────
if [[ "$MODE" == "check" ]]; then
  print_banner "Quicky (Mango Stacking)  -  System & Dependency Check" "Dry-run mode: inspecting system without making changes"
elif (( UPDATE_MODE )); then
  print_banner "Quicky (Mango Stacking)  -  Updater" "Updating your Quicky Quickshell bar for mango_stacking"
else
  print_banner "Quicky (Mango Stacking)  -  Quickshell Bar" "Interactive installer for Arch-based Linux"
fi

audio_label="none detected (will install PipeWire + WirePlumber)"
if (( HAS_WPCTL )); then audio_label="PipeWire (wpctl)"
elif (( HAS_PACTL )); then audio_label="PulseAudio (pactl)"
fi

if [[ -n "$WIFI_DAEMON_NAME" ]]; then
  if [[ -n "$IP_STACK_NOTE" && "$WIFI_DAEMON_NAME" != NetworkManager* ]]; then
    net_label="$WIFI_DAEMON_NAME + $IP_STACK_NOTE (detected, working alongside)"
  else
    net_label="$WIFI_DAEMON_NAME (detected, working alongside)"
  fi
elif [[ -n "$IP_STACK_NOTE" ]]; then
  net_label="$IP_STACK_NOTE active (no Wi-Fi daemon — will pair with iwd)"
else
  net_label="no Wi-Fi daemon active (will set up $WIFI_TARGET)"
fi

printf '  %s%-14s%s %s %s(%s; override with --laptop / --desktop)%s\n' \
  "$C_DIM" "Machine:" "$C_RESET" "$( (( IS_LAPTOP )) && echo laptop || echo desktop )" "$C_DIM" "$how" "$C_RESET"
printf '  %s%-14s%s %s\n' \
  "$C_DIM" "GPU / Audio:" "$C_RESET" "$( (( HAS_NVIDIA )) && echo 'NVIDIA GPU' || echo 'No NVIDIA GPU' )  |  $audio_label"
printf '  %s%-14s%s %s%s\n' \
  "$C_DIM" "Wi-Fi / Net:" "$C_RESET" "$net_label" "${WIFI_DAEMON_PATH:+  [$WIFI_DAEMON_PATH]}"
printf '  %s%-14s%s %s\n' \
  "$C_DIM" "Bluetooth:" "$C_RESET" "$BT_LABEL"
printf '  %s%-14s%s %s\n' \
  "$C_DIM" "Package mgr:" "$C_RESET" "${PM[*]}"
if (( COPY_FILES )); then
  printf '  %s%-14s%s %s\n' "$C_DIM" "Install dir:" "$C_RESET" "$INSTALL_DIR"
  printf '  %s%-14s%s %s\n' "$C_DIM" "Config file:" "$C_RESET" "$USER_CFG_FILE"
  printf '  %s%-14s%s %s %s(fallback: %s)%s\n' \
    "$C_DIM" "Launcher:" "$C_RESET" "$BIN_DIR/quicky-mango_stacking" "$C_DIM" "$HOME/.local/bin/quicky-mango_stacking" "$C_RESET"
  printf '  %s%-14s%s %s %s(session-aware; fallback: %s)%s\n' \
    "$C_DIM" "Dispatcher:" "$C_RESET" "$BIN_DIR/quicky" "$C_DIM" "$HOME/.local/bin/quicky" "$C_RESET"
fi

TOTAL_STEPS=4
if [[ "$MODE" == "check" ]] || (( ! COPY_FILES )); then
  TOTAL_STEPS=2
fi

# ── Step 1: Dependency scan ─────────────────────────────────────
section "1/$TOTAL_STEPS" "Checking Dependencies"

missing_req=()
missing_opt=()
manual=()
declare -A seen_req=()
declare -A seen_opt=()
declare -A pkg_desc=()
count_ok=0
count_skip=0

printf '  %s%-4s%-17s %-23s %s%s\n' "$C_DIM$C_BOLD" "ST" "COMMAND" "PACKAGE" "USED FOR" "$C_RESET"
printf '  %s%s%s\n' "$C_DIM" "$(hr_line 72)" "$C_RESET"

for entry in "${DEPS[@]}"; do
  IFS='|' read -r kind cmd pkg desc <<<"$entry"
  ok=0
  skip_reason=""
  if [[ "$kind" == "lap" && "$IS_LAPTOP" -eq 0 ]]; then
    skip_reason="skipped: desktop"
  else
    if [[ "$cmd" == "-" ]]; then
      have_pkg "$pkg" && ok=1
    else
      command -v "$cmd" >/dev/null 2>&1 && ok=1
    fi
  fi

  if (( ! ok )) && [[ -z "$skip_reason" ]]; then
    case "$kind" in
      lap)
        if [[ "$pkg" == "power-profiles-daemon" ]] && have_pkg tlp; then
          skip_reason="skipped: TLP installed (left as is)"
        fi
        ;;
      nv)  (( ! HAS_NVIDIA )) && skip_reason="skipped: no NVIDIA GPU" ;;
      pw)  (( NATIVE_PA_ONLY )) && skip_reason="skipped: native PulseAudio active" ;;
      net_nm)
        if [[ "$WIFI_TARGET" != "networkmanager" ]]; then
          skip_reason="skipped: ${WIFI_DAEMON_NAME:-iwd + ${IP_STACK_NOTE:-networkd}}"
        fi
        ;;
      net_iwd)
        if [[ "$WIFI_TARGET" != "iwd" ]]; then
          skip_reason="skipped: ${WIFI_DAEMON_NAME:-NetworkManager}"
        fi
        ;;
      alt)
        if (( ! NATIVE_PA_ONLY )); then
          if (( HAS_WPCTL )) || [[ -n "${seen_req[wireplumber]+x}" ]] || have_pkg pipewire; then
            skip_reason="skipped: PipeWire active"
          fi
        fi
        ;;
      req) [[ "$cmd" == "wpctl" ]] && (( NATIVE_PA_ONLY )) && skip_reason="skipped: native PulseAudio active" ;;
    esac
  fi

  if (( ok )); then
    st_color="$C_GREEN"
    st_sym="$SYM_OK"
    (( ++count_ok ))
  elif [[ -n "$skip_reason" ]]; then
    st_color="$C_DIM"
    st_sym="$SYM_SKIP"
    (( ++count_skip ))
  elif [[ "$pkg" == "-" ]]; then
    st_color="$C_RED$C_BOLD"
    st_sym="$SYM_WARN"
    manual+=("$cmd ($desc)")
  elif [[ "$kind" == "req" || "$kind" == "pw" || "$kind" == "bt" || "$kind" == "net_nm" || "$kind" == "net_iwd" || "$kind" == "lap" ]]; then
    st_color="$C_RED$C_BOLD"
    st_sym="$SYM_ERR"
    if [[ -z "${seen_req[$pkg]+x}" ]]; then
      seen_req["$pkg"]=1
      missing_req+=("$pkg")
    fi
    if [[ -n "${pkg_desc[$pkg]+x}" ]]; then
      pkg_desc["$pkg"]="${pkg_desc[$pkg]}; $desc"
    else
      pkg_desc["$pkg"]="$desc"
    fi
  else
    st_color="$C_YELLOW"
    st_sym="$SYM_OPT"
    if [[ -z "${seen_opt[$pkg]+x}" ]]; then
      seen_opt["$pkg"]=1
      missing_opt+=("$pkg")
    fi
    if [[ -n "${pkg_desc[$pkg]+x}" ]]; then
      pkg_desc["$pkg"]="${pkg_desc[$pkg]}; $desc"
    else
      pkg_desc["$pkg"]="$desc"
    fi
  fi

  if [[ -n "$skip_reason" ]]; then
    note=" ${C_DIM}[$skip_reason]${C_RESET}"
  else
    case "$kind" in
      opt|alt) note=" ${C_DIM}[optional]${C_RESET}" ;;
      bt|net_nm|net_iwd) note=" ${C_DIM}[auto-required if absent]${C_RESET}" ;;
      lap)                    note=" ${C_DIM}[required, laptop]${C_RESET}" ;;
      nv)                     note=" ${C_DIM}[optional, NVIDIA]${C_RESET}" ;;
      *)                      note="" ;;
    esac
  fi
  printf '  %s%s%s%s%-17s %-23s %s%s\n' "$st_color" "$st_sym" "$C_RESET" "$SYM_GAP" "$cmd" "$pkg" "$desc" "$note"
done

echo
req_color="$C_GREEN"; (( ${#missing_req[@]} > 0 )) && req_color="$C_RED$C_BOLD"
opt_color="$C_GREEN"; (( ${#missing_opt[@]} > 0 )) && opt_color="$C_YELLOW"
printf '  %sSummary:%s %s%d installed (ignored)%s  |  %s%d required missing%s  |  %s%d optional missing%s  |  %s%d hardware-skipped%s\n' \
  "$C_BOLD" "$C_RESET" \
  "$C_GREEN" "$count_ok" "$C_RESET" \
  "$req_color" "${#missing_req[@]}" "$C_RESET" \
  "$opt_color" "${#missing_opt[@]}" "$C_RESET" \
  "$C_DIM" "$count_skip" "$C_RESET"

for m in "${manual[@]+"${manual[@]}"}"; do
  warn "Install manually: $m"
done

# Candidate missing packages respecting --required.
cand_req=("${missing_req[@]+"${missing_req[@]}"}")
cand_opt=()
if (( WITH_OPT )); then
  cand_opt=("${missing_opt[@]+"${missing_opt[@]}"}")
elif (( ${#missing_opt[@]} > 0 )); then
  info "Optional packages skipped due to --required: ${missing_opt[*]}"
fi
cand_all=("${cand_req[@]+"${cand_req[@]}"}" "${cand_opt[@]+"${cand_opt[@]}"}")

# ── Step 2: Review plan & user agreement ────────────────────────
section "2/$TOTAL_STEPS" "Review Plan & Confirmation"

step_n=1
if (( ${#cand_all[@]} == 0 )); then
  ok_msg "All dependencies are already installed (existing packages will be ignored)."
else
  printf '  %s%d. Missing dependencies%s %s(already-installed packages are ignored)%s:\n' \
    "$C_BOLD" "$step_n" "$C_RESET" "$C_DIM" "$C_RESET"
  (( ++step_n ))
  for p in "${cand_req[@]+"${cand_req[@]}"}"; do
    printf '     %s%s%s %-22s %s[required]%s  %s\n' \
      "$C_RED" "$SYM_BULLET" "$C_RESET" "$p" "$C_RED" "$C_RESET" "${pkg_desc[$p]:-}"
  done
  for p in "${cand_opt[@]+"${cand_opt[@]}"}"; do
    printf '     %s%s%s %-22s %s[optional]%s  %s\n' \
      "$C_YELLOW" "$SYM_BULLET" "$C_RESET" "$p" "$C_YELLOW" "$C_RESET" "${pkg_desc[$p]:-}"
  done
  printf '     %sCommand:%s %s %s\n' "$C_DIM" "$C_RESET" "${PM[*]}" "${cand_all[*]}"
fi

if (( COPY_FILES )); then
  if [[ "$real_src" == "$real_dst" ]]; then
    printf '  %s%d. Shell files:%s Already running from %s (nothing to copy).\n' \
      "$C_BOLD" "$step_n" "$C_RESET" "$INSTALL_DIR"
  elif [[ -d "$INSTALL_DIR" && -e "$INSTALL_DIR/$MARKER" ]]; then
    printf '  %s%d. Shell files:%s Update %s in place (keeps config.json & custom themes/*.json).\n' \
      "$C_BOLD" "$step_n" "$C_RESET" "$INSTALL_DIR"
  elif [[ -d "$INSTALL_DIR" && ! -L "$INSTALL_DIR" ]]; then
    printf '  %s%d. Shell files:%s Back up existing %s to .bak-<timestamp>, then install there.\n' \
      "$C_BOLD" "$step_n" "$C_RESET" "$INSTALL_DIR"
  else
    printf '  %s%d. Shell files:%s Install into %s.\n' \
      "$C_BOLD" "$step_n" "$C_RESET" "$INSTALL_DIR"
  fi
  (( ++step_n ))

  printf '  %s%d. Launcher CLI:%s Install %squicky-mango_stacking%s + session-aware %squicky%s dispatcher to %s (fallback: ~/.local/bin).\n' \
    "$C_BOLD" "$step_n" "$C_RESET" "$C_BOLD" "$C_RESET" "$C_BOLD" "$C_RESET" "$BIN_DIR"
  (( ++step_n ))

  printf '  %s%d. mango_stacking config:%s Ensure %s + %s and source line in %s.\n' \
    "$C_BOLD" "$step_n" "$C_RESET" "$mango_quicky" "$mango_theme" "$mango_main"
  (( ++step_n ))

  if (( will_remove_src )); then
    printf '  %s%d. Cleanup:%s Remove downloaded source folder %s after install succeeds %s(--keep-source to keep)%s.\n' \
      "$C_BOLD" "$step_n" "$C_RESET" "$SRC" "$C_DIM" "$C_RESET"
  elif [[ "$real_src" != "$real_dst" ]]; then
    printf '  %s%d. Cleanup:%s Keep source folder %s.\n' \
      "$C_BOLD" "$step_n" "$C_RESET" "$SRC"
  fi
fi

# Dry-run exits after showing the complete plan (plus Qt mismatch check).
if [[ "$MODE" == "check" ]]; then
  if command -v qs >/dev/null 2>&1; then
    qs_ver_out="$(timeout 3 qs -V 2>&1 || true)"
    if grep -qi "built against Qt" <<<"$qs_ver_out"; then
      echo
      warn "Quickshell was built against an older Qt version:"
      grep -i "built against Qt" <<<"$qs_ver_out" | sed 's/^/    /'
      info "Run 'bash install.sh --rebuild' to rebuild quickshell against your current Qt."
    elif [[ "$qs_ver_out" =~ quickshell[[:space:]]+([0-9]+)\.([0-9]+) ]] && (( 10#${BASH_REMATCH[1]} == 0 && 10#${BASH_REMATCH[2]} < 3 )); then
      echo
      warn "Detected Quickshell ${BASH_REMATCH[1]}.${BASH_REMATCH[2]}; Quicky requires >= 0.3.0."
    fi
  fi
  echo
  ok_msg "Check complete — no changes were made (--check mode)."
  exit 0
fi

# ── Consent 1: Missing dependencies ─────────────────────────────
chosen_pkgs=()
if (( ${#cand_all[@]} > 0 )); then
  echo
  if (( YES )); then
    chosen_pkgs=("${cand_all[@]}")
    info "Auto-accepting (--yes) missing packages: ${chosen_pkgs[*]}"
  elif (( ${#cand_req[@]} > 0 && ${#cand_opt[@]} > 0 )); then
    printf '  %sDo you agree to install the missing dependencies above?%s\n' "$C_BOLD" "$C_RESET"
    printf '    %s[a]%s Install ALL missing (%d required + %d optional)  %s(recommended)%s\n' \
      "$C_GREEN$C_BOLD" "$C_RESET" "${#cand_req[@]}" "${#cand_opt[@]}" "$C_DIM" "$C_RESET"
    printf '    %s[r]%s Install REQUIRED only (%d package%s)\n' \
      "$C_CYAN$C_BOLD" "$C_RESET" "${#cand_req[@]}" "$( (( ${#cand_req[@]} == 1 )) && echo '' || echo 's' )"
    printf '    %s[s]%s Skip dependency installation\n' "$C_YELLOW$C_BOLD" "$C_RESET"
    printf '    %s[q]%s Cancel and exit\n' "$C_RED$C_BOLD" "$C_RESET"
    while true; do
      ans=""
      if ! IFS= read -r -p "  ${C_BOLD}${SYM_ARROW}${C_RESET} Choose ${C_DIM}[a/r/s/q]${C_RESET}: " ans; then
        echo
        die "Non-interactive stdin detected; run in a terminal or pass --yes."
      fi
      ans="$(trim "$ans")"
      case "${ans,,}" in
        a|all)      chosen_pkgs=("${cand_all[@]}"); break ;;
        r|req|required) chosen_pkgs=("${cand_req[@]}"); break ;;
        s|skip)     chosen_pkgs=(); info "Skipping dependency installation."; break ;;
        q|quit|cancel)
          info "Installation cancelled. No changes were made."
          exit 0
          ;;
        *) warn "Please enter 'a' (all), 'r' (required), 's' (skip), or 'q' (cancel)." ;;
      esac
    done
  else
    printf '  %sDo you agree to install the %d missing package(s) above?%s\n' "$C_BOLD" "${#cand_all[@]}" "$C_RESET"
    printf '    %s[y]%s Yes, install missing packages\n' "$C_GREEN$C_BOLD" "$C_RESET"
    printf '    %s[s]%s Skip dependency installation\n' "$C_YELLOW$C_BOLD" "$C_RESET"
    printf '    %s[q]%s Cancel and exit\n' "$C_RED$C_BOLD" "$C_RESET"
    while true; do
      ans=""
      if ! IFS= read -r -p "  ${C_BOLD}${SYM_ARROW}${C_RESET} Choose ${C_DIM}[y/s/q]${C_RESET}: " ans; then
        echo
        die "Non-interactive stdin detected; run in a terminal or pass --yes."
      fi
      ans="$(trim "$ans")"
      case "${ans,,}" in
        y|yes)      chosen_pkgs=("${cand_all[@]}"); break ;;
        s|skip)     chosen_pkgs=(); info "Skipping dependency installation."; break ;;
        q|quit|cancel)
          info "Installation cancelled. No changes were made."
          exit 0
          ;;
        *) warn "Please enter 'y' (yes), 's' (skip), or 'q' (cancel)." ;;
      esac
    done
  fi
fi

# ── Consent 2: Proceed with file & MangoWM installation ─────────
if (( COPY_FILES && ! UPDATE_MODE && ! YES )); then
  echo
  if ! ask_yn "Proceed with installing Quicky according to the plan above?" "n"; then
    info "Installation cancelled. No changes were made."
    exit 0
  fi
fi

# ── Execute dependency installation ─────────────────────────────
newly_installed_pkgs=()
newly_installed_deps=()
newly_enabled_svcs=()
if (( ${#chosen_pkgs[@]} > 0 )); then
  echo
  declare -A pre_install_have=()
  declare -A pre_all_pkgs=()
  for p in "${!INSTALLED_PKGS[@]}"; do
    pre_all_pkgs["$p"]=1
  done
  for p in "${chosen_pkgs[@]}"; do
    have_pkg "$p" && pre_install_have["$p"]=1
  done
  pkg_rc=0
  if [[ "$PM_NAME" == "pacman" ]] && ! command -v sudo >/dev/null 2>&1; then
    err_msg "'sudo' was not found, so pacman cannot run as a normal user."
    info "Install these packages as root: pacman -S --needed ${chosen_pkgs[*]}"
    pkg_rc=127
  else
    info "Running: ${PM[*]} ${chosen_pkgs[*]}"
    "${PM[@]}" "${chosen_pkgs[@]}" || pkg_rc=$?
  fi
  refresh_pkg_cache

  still_missing=()
  declare -A newly_explicit_set=()
  for p in "${chosen_pkgs[@]}"; do
    if have_pkg "$p"; then
      if [[ -z "${pre_install_have[$p]+x}" ]]; then
        newly_installed_pkgs+=("$p")
        newly_explicit_set["$p"]=1
      fi
    else
      still_missing+=("$p")
    fi
  done
  for p in "${!INSTALLED_PKGS[@]}"; do
    if [[ -z "${pre_all_pkgs[$p]+x}" && -z "${newly_explicit_set[$p]+x}" ]]; then
      newly_installed_deps+=("$p")
    fi
  done

  if (( pkg_rc != 0 || ${#still_missing[@]} > 0 )); then
    echo
    if (( pkg_rc != 0 )); then
      warn "Package manager exited with status $pkg_rc."
    fi
    if (( ${#still_missing[@]} > 0 )); then
      warn "Still not installed: ${still_missing[*]}"
      if [[ "$PM_NAME" == "pacman" ]]; then
        info "If any package is AUR-only on your distro, install 'paru' or 'yay' and re-run install.sh."
      fi
    fi
    if (( COPY_FILES )); then
      if (( ! YES )) && ! ask_yn "Continue installing Quicky files anyway?" "n"; then
        info "Stopped before modifying files. Fix the package issue and re-run install.sh."
        exit 1
      fi
    else
      exit 1
    fi
  else
    ok_msg "Installed missing packages: ${chosen_pkgs[*]}"
  fi
fi

# ── Services & Quickshell runtime check ─────────────────────────
if [[ -d /run/systemd/system ]]; then
  # Power profiles: power-profiles-daemon only. The installer must NEVER install TLP or remove
  # power-profiles-daemon: switching this laptop (ASUS TUF A15, NVIDIA hybrid) to TLP + tlp-pd on
  # 2026-12-10 caused hard reboots within minutes of boot until TLP was removed again.
  if (( IS_LAPTOP )) && have_pkg power-profiles-daemon && ! have_pkg tlp \
     && ! systemctl is-enabled --quiet power-profiles-daemon.service 2>/dev/null; then
    if (( YES )) || { [[ -t 0 ]] && ask_yn "Enable and start power-profiles-daemon now?" "y"; }; then
      if sudo systemctl enable --now power-profiles-daemon.service; then
        newly_enabled_svcs+=("power-profiles-daemon.service")
      else
        warn "Could not enable power-profiles-daemon.service."
      fi
    fi
  fi
  if (( IS_LAPTOP )) && have_pkg upower && ! systemctl is-active --quiet upower.service 2>/dev/null; then
    if (( YES )) || { [[ -t 0 ]] && ask_yn "Enable and start upower.service now for battery monitoring?" "y"; }; then
      was_up_enabled=0
      systemctl is-enabled --quiet upower.service 2>/dev/null && was_up_enabled=1
      if sudo systemctl enable --now upower.service; then
        (( ! was_up_enabled )) && newly_enabled_svcs+=("upower.service")
        ok_msg "Enabled and started upower.service"
      else
        warn "Could not enable upower.service."
      fi
    fi
  fi
  if have_pkg bluez; then
    bt_just_enabled=0
    if ! systemctl is-active --quiet bluetooth 2>/dev/null; then
      if (( ! UPDATE_MODE && ! YES )) && [[ -t 0 ]] && ask_yn "Enable and start bluetooth.service now (kept powered off by default)?" "n"; then
        was_bt_enabled=0
        systemctl is-enabled --quiet bluetooth 2>/dev/null && was_bt_enabled=1
        if sudo systemctl enable --now bluetooth; then
          (( ! was_bt_enabled )) && newly_enabled_svcs+=("bluetooth.service")
          bt_just_enabled=1
          ok_msg "Enabled and started bluetooth.service"
        else
          warn "Could not enable bluetooth.service."
        fi
      fi
    fi

    # Keep Bluetooth disabled by default on install/update (AutoEnable=false + power off idle adapter).
    if [[ -f /etc/bluetooth/main.conf ]] && command -v python3 >/dev/null 2>&1 \
       && { (( bt_just_enabled )) || sudo -n true 2>/dev/null; }; then
      sudo -n python3 - /etc/bluetooth/main.conf <<'PY' >/dev/null 2>&1 || true
import os, re, sys
path = sys.argv[1]
with open(path, "r", encoding="utf-8") as f:
    lines = f.readlines()
out = []
in_policy = False
found_policy = False
updated = False
for line in lines:
    m = re.match(r"^\s*\[([^\]]+)\]\s*$", line)
    if m:
        if in_policy and not updated:
            out.append("AutoEnable=false\n")
            updated = True
        in_policy = (m.group(1).strip() == "Policy")
        if in_policy:
            found_policy = True
        out.append(line)
        continue
    if in_policy and re.match(r"^\s*#?\s*AutoEnable\s*=", line):
        if not updated:
            out.append("AutoEnable=false\n")
            updated = True
        continue
    out.append(line)
if not found_policy:
    if out and not out[-1].endswith("\n"):
        out.append("\n")
    out.append("\n[Policy]\nAutoEnable=false\n")
elif in_policy and not updated:
    out.append("AutoEnable=false\n")
if out != lines:
    tmp = path + ".quicky.tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.writelines(out)
    os.replace(tmp, path)
PY
    fi

    if systemctl is-active --quiet bluetooth 2>/dev/null && command -v bluetoothctl >/dev/null 2>&1; then
      if ! bluetoothctl devices Connected 2>/dev/null | grep -q .; then
        if bluetoothctl power off >/dev/null 2>&1; then
          ok_msg "Bluetooth disabled by default (toggle on in Quick Settings when needed)"
        fi
      fi
    fi
  fi

  # Ensure an active Wi-Fi daemon is running alongside any existing network stack.
  if [[ -z "$WIFI_DAEMON_NAME" ]]; then
    if [[ "$WIFI_TARGET" == "iwd" ]] && have_pkg iwd && ! systemctl is-active --quiet iwd 2>/dev/null; then
      if (( YES )) || { [[ -t 0 ]] && ask_yn "Enable and start iwd.service now for Wi-Fi scanning${IP_STACK_NOTE:+ (alongside $IP_STACK_NOTE)}?" "y"; }; then
        if sudo systemctl enable --now iwd.service; then
          newly_enabled_svcs+=("iwd.service")
          WIFI_DAEMON_NAME="iwd"
          ok_msg "Enabled and started iwd.service"
        else
          warn "Could not enable iwd.service."
        fi
      fi
    elif [[ "$WIFI_TARGET" == "networkmanager" ]] && have_pkg networkmanager && ! systemctl is-active --quiet NetworkManager 2>/dev/null; then
      if (( YES )) || { [[ -t 0 ]] && ask_yn "Enable and start NetworkManager.service now for Wi-Fi & Ethernet?" "y"; }; then
        if sudo systemctl enable --now NetworkManager.service; then
          newly_enabled_svcs+=("NetworkManager.service")
          WIFI_DAEMON_NAME="NetworkManager"
          ok_msg "Enabled and started NetworkManager.service"
        else
          warn "Could not enable NetworkManager.service."
        fi
      fi
    fi
  fi

  # Warn clearly if conflicting network / Wi-Fi daemons are active simultaneously.
  if (( NET_NM && NET_IWD && ! NET_NM_IWD )); then
    warn "Conflicting Wi-Fi daemons active: NetworkManager AND iwd (without wifi.backend=iwd)."
    info "Disable one to prevent drops: 'sudo systemctl disable --now iwd' OR 'sudo systemctl disable --now NetworkManager'."
  elif (( ! NET_NM && NET_IWD && NET_WPA )); then
    warn "Conflicting Wi-Fi daemons active: iwd AND wpa_supplicant — disable one to prevent Wi-Fi drops."
  elif (( NET_NM && NET_DHCP )); then
    warn "Conflicting network daemons active: NetworkManager AND dhcpcd — disable one to prevent DHCP fights."
  fi
fi

# Detect Qt build/runtime mismatch or outdated Quickshell (< 0.3.0).
if command -v qs >/dev/null 2>&1; then
  qs_ver_out="$(timeout 3 qs -V 2>&1 || true)"
  if grep -qi "built against Qt" <<<"$qs_ver_out"; then
    echo
    warn "Quickshell was built against an older Qt version:"
    grep -i "built against Qt" <<<"$qs_ver_out" | sed 's/^/    /'
    if (( ! YES )) && [[ -t 0 ]] && ask_yn "Rebuild quickshell against your current Qt now?" "n"; then
      rebuild_quickshell || warn "Quickshell rebuild failed; you can retry later with 'bash install.sh --rebuild'."
    else
      info "Run 'bash install.sh --rebuild' later to rebuild quickshell."
    fi
  elif [[ "$qs_ver_out" =~ quickshell[[:space:]]+([0-9]+)\.([0-9]+) ]] && (( 10#${BASH_REMATCH[1]} == 0 && 10#${BASH_REMATCH[2]} < 3 )); then
    warn "Detected Quickshell ${BASH_REMATCH[1]}.${BASH_REMATCH[2]}; Quicky requires Quickshell >= 0.3.0."
  fi
else
  warn "'qs' (quickshell) is not installed yet — 'quicky-mango_stacking' will need quickshell before it can launch."
fi

if (( ! COPY_FILES )); then
  echo
  ok_msg "Dependency setup complete (--deps-only)."
  exit 0
fi

# ── Step 3: Files & Launcher ────────────────────────────────────
section "3/4" "Installing Files & Launcher"

# Capture repo metadata BEFORE any cleanup.
repo_url="${QUICKY_REPO:-}"
if [[ -z "$repo_url" ]]; then
  origin_url="$(git -C "$SRC" remote get-url origin 2>/dev/null || true)"
  if [[ "$origin_url" =~ ^git@github\.com:([^/]+/.+)$ ]]; then
    repo_url="https://github.com/${BASH_REMATCH[1]}"
  elif [[ "$origin_url" =~ ^https?:// ]]; then
    repo_url="$origin_url"
  fi
fi
[[ -z "$repo_url" ]] && repo_url="https://github.com/Pantertauzan/quicky-shell"
repo_url="${repo_url%.git}"
repo_branch="${QUICKY_BRANCH:-$(git -C "$SRC" rev-parse --abbrev-ref HEAD 2>/dev/null || true)}"
[[ -z "$repo_branch" || "$repo_branch" == "HEAD" ]] && repo_branch="mango_stacking"

if [[ "$real_src" == "$real_dst" ]]; then
  ok_msg "Already running from $INSTALL_DIR: nothing to copy."
else
  # Leftover cleanup: a symlink (e.g. to an old dev folder) is only removed, never its target.
  if [[ -L "$INSTALL_DIR" ]]; then
    info "Removing old symlink $INSTALL_DIR -> $(readlink "$INSTALL_DIR")"
    rm "$INSTALL_DIR"
  fi

  if [[ -d "$INSTALL_DIR" && ! -e "$INSTALL_DIR/$MARKER" ]]; then
    # Someone else's config: keep it, never delete it.
    backup="$INSTALL_DIR.bak-$(date +%Y%m%d-%H%M%S)"
    warn "Existing non-quicky Quickshell config found; moving it to $backup"
    mv "$INSTALL_DIR" "$backup"
  fi

  if [[ -d "$INSTALL_DIR" ]]; then
    # Previous install of this bar: update files atomically in place (never rm -rf before copy,
    # so a live Quickshell hot-reload never sees missing bar/Bar.qml mid-install).
    info "Updating $INSTALL_DIR (config.json and custom themes/*.json are kept)"
  else
    info "Installing to $INSTALL_DIR"
    mkdir -p "$INSTALL_DIR"
  fi

  # Migrate from an older install placed directly in ~/.config/quickshell:
  # Quickshell ignores named configs (`qs -c quicky`) while ~/.config/quickshell/shell.qml exists.
  migrating_root=0
  if [[ "$real_dst" != "$real_old" && -e "$old_root/$MARKER" ]]; then
    migrating_root=1
    if [[ ! -e "$INSTALL_DIR/config.json" && -f "$old_root/config.json" ]]; then
      info "Migrating config.json from $old_root"
      cp "$old_root/config.json" "$INSTALL_DIR/config.json"
    fi
  fi

  mkdir -p "$(dirname "$INSTALL_DIR")"
  stage_dir="$(mktemp -d "$(dirname "$INSTALL_DIR")/.quicky-stage.XXXXXX")"
  tar -C "$SRC" --exclude=./.git --exclude=./.gitignore --exclude=./.claude \
      --exclude=./config.json --exclude=./config.json.tmp \
      --exclude=./.quicky-shell --exclude=./.quicky-manifest \
      --exclude='__pycache__' --exclude='*.pyc' -cf - . \
    | tar -C "$stage_dir" -xf -
  if [[ ! -f "$stage_dir/shell.qml" ]]; then
    die "Staged archive is missing shell.qml; aborting without modifying $INSTALL_DIR."
  fi

  declare -A keep_files=()
  while IFS= read -r -d '' rel; do
    rel="${rel#./}"
    [[ -n "$rel" ]] && mkdir -p "$INSTALL_DIR/$rel"
  done < <(cd "$stage_dir" && find . -mindepth 1 -type d -print0)

  while IFS= read -r -d '' rel; do
    rel="${rel#./}"
    keep_files["$rel"]=1
    [[ "$rel" == "shell.qml" ]] && continue
    mv -f "$stage_dir/$rel" "$INSTALL_DIR/$rel"
  done < <(cd "$stage_dir" && find . -type f -print0)

  # Move shell.qml last so Quickshell's file watcher sees all supporting files already in place.
  mv -f "$stage_dir/shell.qml" "$INSTALL_DIR/shell.qml"
  touch "$INSTALL_DIR/$MARKER"

  while IFS= read -r -d '' rel; do
    rel="${rel#./}"
    [[ "$rel" == "config.json" || "$rel" == "$MARKER" || "$rel" == ".quicky-manifest" || "$rel" == themes/*.json ]] && continue
    [[ -z "${keep_files[$rel]+x}" ]] && rm -f "$INSTALL_DIR/$rel"
  done < <(cd "$INSTALL_DIR" && find . -type f -print0)
  rm -f "$INSTALL_DIR/themes/quicky-sky.json" "$INSTALL_DIR/themes/quicky-warm.json" "$INSTALL_DIR/themes/cross-my-heart.json"
  find "$INSTALL_DIR" -mindepth 1 -type d -empty -delete
  rm -rf "$stage_dir"
  stage_dir=""
  ok_msg "Shell files installed to $INSTALL_DIR"

  if (( migrating_root )); then
    info "Cleaning up old install in $old_root (keeping named configs)"
    while IFS= read -r -d '' entry; do
      real_entry="$(readlink -f "$entry" 2>/dev/null || echo "$entry")"
      [[ "$real_entry" == "$real_dst" || "$real_entry" == "$real_src" ]] && continue
      [[ -d "$entry" && -e "$entry/shell.qml" ]] && continue
      rm -rf "$entry"
    done < <(find "$old_root" -mindepth 1 -maxdepth 1 -print0)
  fi
fi

# Persist exact packages, transitive dependencies, & systemd services installed/enabled by Quicky
# for clean uninstall. Screen-sharing portals (xdg-desktop-portal / xdg-desktop-portal-wlr) are
# intentionally excluded so they remain on the system even if Quicky is uninstalled.
manifest_file="$INSTALL_DIR/.quicky-manifest"
touch "$manifest_file"
for p in "${newly_installed_pkgs[@]+"${newly_installed_pkgs[@]}"}"; do
  case "$p" in
    xdg-desktop-portal|xdg-desktop-portal-*) continue ;;
  esac
  grep -qx "PKG=$p" "$manifest_file" 2>/dev/null || printf 'PKG=%s\n' "$p" >>"$manifest_file"
done
for d in "${newly_installed_deps[@]+"${newly_installed_deps[@]}"}"; do
  case "$d" in
    xdg-desktop-portal|xdg-desktop-portal-*|systemd|bash|glibc|coreutils|pacman|sudo|linux|linux-*|filesystem|base|mango|mango_stacking|mangowm|wayland|wlroots*) continue ;;
  esac
  if ! grep -qx "PKG=$d" "$manifest_file" 2>/dev/null && ! grep -qx "DEP=$d" "$manifest_file" 2>/dev/null; then
    printf 'DEP=%s\n' "$d" >>"$manifest_file"
  fi
done
for s in "${newly_enabled_svcs[@]+"${newly_enabled_svcs[@]}"}"; do
  grep -qx "SVC=$s" "$manifest_file" 2>/dev/null || printf 'SVC=%s\n' "$s" >>"$manifest_file"
done

# Build the `quicky-mango_stacking` launcher CLI wrapper.
tmp_bin="$(mktemp)"
if [[ "$INSTALL_DIR" == "$CFG_HOME/quickshell/quicky-mango_stacking" ]]; then
  dir_line='DIR="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/quicky-mango_stacking"'
else
  printf -v dir_line 'DIR=%q' "$INSTALL_DIR"
fi
printf -v repo_line 'REPO=%q; [[ -n "${QUICKY_REPO:-}" ]] && REPO="$QUICKY_REPO"' "$repo_url"
printf -v branch_line 'BRANCH=%q; [[ -n "${QUICKY_BRANCH:-}" ]] && BRANCH="$QUICKY_BRANCH"' "$repo_branch"

{
  printf '#!/usr/bin/env bash\n'
  printf 'export QUICKY_VARIANT="mango_stacking"\n'
  printf 'export QUICKY_CONFIG="${QUICKY_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/quicky/mango_stacking/config.json}"\n'
  printf '%s\n' "$dir_line"
  cat <<'WRAPPER_HEAD'
if [[ "${1:-}" == "help" || "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  shift
  if [[ -f "$DIR/scripts/help.sh" ]]; then
    exec bash "$DIR/scripts/help.sh" --dir "$DIR" "$@"
  fi
fi
if [[ "${1:-}" == "config" ]]; then
  shift
  exec bash "$DIR/scripts/config-share.sh" path "$@"
fi
if [[ "${1:-}" == "files" ]]; then
  if [[ ! -f "$DIR/scripts/files.sh" ]]; then
    echo "Error: $DIR/scripts/files.sh not found." >&2
    exit 1
  fi
  exec bash "$DIR/scripts/files.sh" "$QUICKY_VARIANT" "$DIR" "$QUICKY_CONFIG"
fi
if [[ "${1:-}" == "export" ]]; then
  shift
  cfg_path="$(bash "$DIR/scripts/config-share.sh" path)"
  exec bash "$DIR/scripts/config-share.sh" export "$cfg_path" "$@"
fi
if [[ "${1:-}" == "import" ]]; then
  shift
  cfg_path="$(bash "$DIR/scripts/config-share.sh" path)"
  exec bash "$DIR/scripts/config-share.sh" import "$cfg_path" "$@"
fi
if [[ "${1:-}" == "screenshot" ]]; then
  shift
  exec bash "$DIR/scripts/screenshot.sh" "$@"
fi
if [[ "${1:-}" == "greeter" ]]; then
  shift
  case "${1:-}" in
    -h|--help|help)
      echo "Usage: quicky-mango_stacking greeter [--disable | --detect-only | --yes]"
      exit 0
      ;;
    --disable|--detect-only)
      exec bash "$DIR/scripts/install-greeter.sh" "$@"
      ;;
  esac
  exec bash "$DIR/scripts/install-greeter.sh" --install "$DIR" "${SUDO_USER:-${USER:-$(id -un)}}" "$@"
fi
if [[ "${1:-}" == "greeter-preview" ]]; then
  shift
  QUICKY_GREETER_ICONS="$DIR/assets/icons" QUICKY_GREETER_WALLS="$DIR/assets/wallpapers" \
    exec qs -p "$DIR/greeter" "$@"
fi
if [[ "${1:-}" == "uninstall" ]]; then
  shift
  if [[ ! -f "$DIR/scripts/uninstall.sh" ]]; then
    echo "Error: $DIR/scripts/uninstall.sh not found." >&2
    exit 1
  fi
  tmp_u="$(mktemp "${TMPDIR:-/tmp}/quicky-uninstall.XXXXXX.sh")" || exit 1
  if ! cp "$DIR/scripts/uninstall.sh" "$tmp_u" || ! chmod 700 "$tmp_u"; then
    rm -f "$tmp_u"
    echo "Error: failed to stage uninstall script." >&2
    exit 1
  fi
  exec bash "$tmp_u" --self-cleanup --dir "$DIR" --bin "$0" "$@"
fi
if [[ "${1:-}" == "update" ]]; then
  set -euo pipefail
  shift
WRAPPER_HEAD
  printf '  %s\n' "$repo_line"
  printf '  REPO="${REPO%%.git}"\n'
  printf '  %s\n' "$branch_line"
  cat <<'WRAPPER_TAIL'
  ARCHIVE="$REPO/archive/refs/heads/$BRANCH.tar.gz"
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/quicky-update.XXXXXX")"
  trap 'rm -rf "$tmp"' EXIT INT TERM
  mkdir -p "$tmp/src"
  echo "Updating Quicky ($BRANCH)..."
  downloaded=0
  if command -v curl >/dev/null 2>&1 \
     && curl -fsSL "$ARCHIVE" -o "$tmp/src.tar.gz" 2>/dev/null \
     && tar -xz --strip-components=1 -C "$tmp/src" -f "$tmp/src.tar.gz" 2>/dev/null; then
    downloaded=1
  fi
  if (( ! downloaded )) && command -v wget >/dev/null 2>&1; then
    rm -rf "$tmp/src" && mkdir -p "$tmp/src"
    if wget -qO "$tmp/src.tar.gz" "$ARCHIVE" 2>/dev/null \
       && tar -xz --strip-components=1 -C "$tmp/src" -f "$tmp/src.tar.gz" 2>/dev/null; then
      downloaded=1
    fi
  fi
  if (( ! downloaded )) && command -v git >/dev/null 2>&1; then
    rm -rf "$tmp/src"
    if GIT_TERMINAL_PROMPT=0 git -c credential.helper= clone --depth 1 --branch "$BRANCH" "$REPO.git" "$tmp/src" 2>/dev/null \
       || { rm -rf "$tmp/src" && GIT_TERMINAL_PROMPT=0 git clone --depth 1 --branch "$BRANCH" "$REPO.git" "$tmp/src" 2>/dev/null; }; then
      downloaded=1
    fi
  fi
  if (( ! downloaded )) || [[ ! -f "$tmp/src/install.sh" ]]; then
    echo "Error: failed to download Quicky ($BRANCH) without login." >&2
    echo "Check your internet connection, or make sure $REPO is public on GitHub." >&2
    exit 1
  fi
  INSTALL_DIR="$DIR" BIN_DIR="$(cd "$(dirname "$0")" && pwd)" QUICKY_REPO="$REPO" QUICKY_BRANCH="$BRANCH" \
    bash "$tmp/src/install.sh" --update --keep-source --restart "$@"
  exit 0
fi
DIR="$(readlink -f "$DIR" 2>/dev/null || printf '%s' "$DIR")"
case "${1:-}" in
  ipc|kill|log|list|msg)
    sub="$1"
    shift
    exec qs "$sub" -p "$DIR" "$@"
    ;;
  *)
    exec qs -p "$DIR" "$@"
    ;;
esac
WRAPPER_TAIL
} >"$tmp_bin"

# Build the shared session-aware `quicky` dispatcher (matches mango verbatim).
tmp_disp="$(mktemp)"
cat <<'DISPATCHER' >"$tmp_disp"
#!/usr/bin/env bash
# Managed by quicky-shell dispatcher — routes `quicky` to the active compositor shell variant.
set -u
BIN_SELF="$(cd "$(dirname "$0")" && pwd)"
find_cli() {
  local name="$1"
  if [[ -x "$BIN_SELF/$name" ]]; then
    printf '%s\n' "$BIN_SELF/$name"
  elif command -v "$name" >/dev/null 2>&1; then
    command -v "$name"
  elif [[ -x "$HOME/.local/bin/$name" ]]; then
    printf '%s\n' "$HOME/.local/bin/$name"
  elif [[ -x "/usr/local/bin/$name" ]]; then
    printf '%s\n' "/usr/local/bin/$name"
  fi
}
desktop_env="${XDG_CURRENT_DESKTOP:-}:${XDG_SESSION_DESKTOP:-}:${DESKTOP_SESSION:-}"
desktop_lower="${desktop_env,,}"
my_uid="$(id -u)"
chosen=""
if [[ -n "${QUICKY_VARIANT:-}" ]]; then
  case "${QUICKY_VARIANT,,}" in
    mango_stacking|mango-stacking) chosen="$(find_cli quicky-mango_stacking)" ;;
    mango) chosen="$(find_cli quicky-mango)" ;;
  esac
fi
if [[ -z "$chosen" ]]; then
  if [[ -n "${MANGO_QS_SOCKET:-}" || "$desktop_lower" == *mango_stacking* || "$desktop_lower" == *mango-stacking* ]]; then
    chosen="$(find_cli quicky-mango_stacking)"
    [[ -z "$chosen" ]] && chosen="$(find_cli quicky-mango)"
  elif [[ -n "${MANGO_INSTANCE_SIGNATURE:-}" || "$desktop_lower" == *mango* ]]; then
    if command -v pgrep >/dev/null 2>&1 && pgrep -u "$my_uid" -x mango_stacking >/dev/null 2>&1; then
      chosen="$(find_cli quicky-mango_stacking)"
    fi
    [[ -z "$chosen" ]] && chosen="$(find_cli quicky-mango)"
    [[ -z "$chosen" ]] && chosen="$(find_cli quicky-mango_stacking)"
  fi
fi
if [[ -z "$chosen" ]] && command -v pgrep >/dev/null 2>&1; then
  if pgrep -u "$my_uid" -x mango_stacking >/dev/null 2>&1; then
    chosen="$(find_cli quicky-mango_stacking)"
  elif pgrep -u "$my_uid" -x mango >/dev/null 2>&1; then
    chosen="$(find_cli quicky-mango)"
  fi
fi
if [[ -z "$chosen" ]]; then
  ms_cli="$(find_cli quicky-mango_stacking)"
  mg_cli="$(find_cli quicky-mango)"
  for cand in "$ms_cli" "$mg_cli"; do
    if [[ -n "$cand" ]]; then
      chosen="$cand"
      break
    fi
  done
fi
if [[ -z "$chosen" ]]; then
  echo "Error: no Quicky shell variant installed (expected quicky-mango_stacking or quicky-mango)." >&2
  exit 1
fi
exec "$chosen" "$@"
DISPATCHER

sudo_install=(sudo)
[[ ! -t 0 ]] && sudo_install=(sudo -n)
files_equal() { command -v cmp >/dev/null 2>&1 && cmp -s "$1" "$2"; }
install_cli_file() {
  local src_file="$1" name="$2" label="$3" out_path=""
  if [[ -f "$BIN_DIR/$name" ]] && files_equal "$src_file" "$BIN_DIR/$name"; then
    out_path="$BIN_DIR/$name"
    ok_msg "$label already up to date: $out_path"
  elif [[ ! -e "$BIN_DIR/$name" && -f "$HOME/.local/bin/$name" ]] && files_equal "$src_file" "$HOME/.local/bin/$name"; then
    out_path="$HOME/.local/bin/$name"
    ok_msg "$label already up to date: $out_path"
  elif [[ -w "$BIN_DIR" ]] || ([[ ! -e "$BIN_DIR" ]] && [[ -w "$(dirname "$BIN_DIR")" ]]); then
    install -Dm755 "$src_file" "$BIN_DIR/$name"
    out_path="$BIN_DIR/$name"
    ok_msg "Installed $label: $out_path"
  elif command -v sudo >/dev/null 2>&1 && { if [[ -t 0 ]]; then info "Installing $label to $BIN_DIR/$name (requires sudo)..."; fi; "${sudo_install[@]}" install -Dm755 "$src_file" "$BIN_DIR/$name"; }; then
    out_path="$BIN_DIR/$name"
    ok_msg "Installed $label: $out_path"
  else
    warn "Could not write to $BIN_DIR/$name; installing to $HOME/.local/bin/$name instead."
    install -Dm755 "$src_file" "$HOME/.local/bin/$name"
    out_path="$HOME/.local/bin/$name"
    ok_msg "Installed $label: $out_path"
    if [[ -f "$BIN_DIR/$name" ]]; then
      warn "An older $BIN_DIR/$name still exists and may shadow $HOME/.local/bin/$name in PATH (update with sudo)."
    fi
  fi
  _LAST_INSTALLED_CLI="$out_path"
}

_LAST_INSTALLED_CLI=""
install_cli_file "$tmp_bin" "$CLI_NAME" "launcher command"
installed_bin="$_LAST_INSTALLED_CLI"
rm -f "$tmp_bin"
tmp_bin=""

_LAST_INSTALLED_CLI=""
install_cli_file "$tmp_disp" "quicky" "shared dispatcher"
installed_disp="$_LAST_INSTALLED_CLI"
rm -f "$tmp_disp"
tmp_disp=""

if [[ "$real_dst" != "$real_old" && -e "$old_root/shell.qml" ]]; then
  warn "$old_root/shell.qml exists; Quickshell ignores 'qs -c quicky' while a root shell.qml is present. Use 'quicky-mango_stacking' (or move/remove $old_root/shell.qml)."
fi

# ── Step 4: mango_stacking config, Portals, Weather & Finish ────
section "4/4" "mango_stacking Config & Finish"

# Ensure xdg-desktop-portal routes ScreenCast & Screenshot to xdg-desktop-portal-wlr on mango_stacking
# (for Discord / browser / OBS screensharing). Left on the system on uninstall.
portal_user_conf="$CFG_HOME/xdg-desktop-portal/mango-portals.conf"
if [[ ! -f "/usr/share/xdg-desktop-portal/mango-portals.conf" \
   && ! -f "/usr/local/share/xdg-desktop-portal/mango-portals.conf" \
   && ! -f "$portal_user_conf" ]]; then
  mkdir -p "$CFG_HOME/xdg-desktop-portal"
  cat >"$portal_user_conf" <<'PORTAL_CONF'
[preferred]
default=gtk;wlr
org.freedesktop.impl.portal.ScreenCast=wlr
org.freedesktop.impl.portal.Screenshot=wlr
PORTAL_CONF
  ok_msg "Configured wlroots screensharing portal: $portal_user_conf"
fi

source_line="source = ./cfg/quicky-quickshell.conf"
if [[ "$mango_dir" == "$HOME/.config/mango_conf" ]]; then
  theme_source_line="source = ~/.config/mango_conf/cfg/quicky-theme.conf"
else
  theme_source_line="source = $mango_theme"
fi

mkdir -p "$mango_cfg_dir"
if [[ ! -f "$mango_theme" ]]; then
  cat >"$mango_theme" <<'THEME_SEED'
# Auto-generated by Quicky (Settings -> Theme / System).
THEME_SEED
fi
portal_env_line="exec_once = dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP"
xwayland_line="xwayland_persistence=0"
layer_rule_line="layer_rule=no_animation:1,no_blur:1,layer_name:^(quicky|quickshell)-"
start_bind_line="bindr=SUPER,Super_L,spawn,quicky-mango_stacking ipc call bar toggleMenu start"
notif_bind_line="bind=SUPER,h,spawn,quicky-mango_stacking ipc call bar toggleMenu notifications"
quick_bind_line="bind=SUPER,a,spawn,quicky-mango_stacking ipc call bar toggleMenu quickSettings"
audio_bind_line="bind=SUPER+CTRL,v,spawn,quicky-mango_stacking ipc call bar toggleAudio"
mango_changed=0
theme_src_pat='^[[:space:]]*source[[:space:]]*=.*quicky-theme\.conf([[:space:]]|$)'
quicky_src_pat='^[[:space:]]*source[[:space:]]*=.*quicky-quickshell\.conf([[:space:]]|$)'
cursor_src_pat='^[[:space:]]*source[[:space:]]*=.*quicky-cursor\.conf([[:space:]]|$)'
mango_has_cfg_glob=0
if [[ -f "$mango_main" ]] && grep -Eq '^[[:space:]]*source[[:space:]]*=.*cfg/\*\.conf([[:space:]]|$)' "$mango_main"; then
  mango_has_cfg_glob=1
fi
remove_mango_lines() {
  local file="$1" pat="$2"
  [[ -f "$file" ]] || return 1
  grep -Eq "$pat" "$file" || return 1
  tmp_mango="$(mktemp "${file}.XXXXXX")"
  grep -Ev "$pat" "$file" >"$tmp_mango" || true
  mv -f "$tmp_mango" "$file"
  tmp_mango=""
  return 0
}
dedup_mango_lines() {
  local file="$1" pat="$2"
  [[ -f "$file" ]] || return 1
  local count
  count="$(grep -Ec "$pat" "$file" || true)"
  (( count > 1 )) || return 1
  tmp_mango="$(mktemp "${file}.XXXXXX")"
  awk -v pat="$pat" '$0 ~ pat { if (seen++) next } { print }' "$file" >"$tmp_mango"
  mv -f "$tmp_mango" "$file"
  tmp_mango=""
  return 0
}

# Clean up retired cursor-theme configuration managed by older Quicky builds.
remove_mango_lines "$mango_quicky" "$cursor_src_pat" && mango_changed=1 || true
remove_mango_lines "$mango_main" "$cursor_src_pat" && mango_changed=1 || true
if [[ -f "$mango_cfg_dir/quicky-cursor.conf" ]]; then
  rm -f "$mango_cfg_dir/quicky-cursor.conf"
  mango_changed=1
fi
cursor_envd="$CFG_HOME/environment.d/90-quicky-cursor.conf"
if [[ -f "$cursor_envd" ]] && grep -q '# Managed by Quicky' "$cursor_envd" 2>/dev/null; then
  rm -f "$cursor_envd"
fi
for cidx in "$HOME/.icons/default/index.theme" "${XDG_DATA_HOME:-$HOME/.local/share}/icons/default/index.theme"; do
  if [[ -f "$cidx" ]] && grep -q '# Managed by Quicky' "$cidx" 2>/dev/null; then
    rm -f "$cidx"
  fi
done
# Strip legacy workspace binds from quicky-theme.conf (now managed in quicky-quickshell.conf).
remove_mango_lines "$mango_theme" '^[[:space:]]*bind[[:space:]]*=.*quicky(-mango(_stacking)?)? ipc call bar (next|prev)Workspace([[:space:]]|$)' && mango_changed=1 || true

write_default_mango_quicky() {
  cat >"$mango_quicky" <<MANGO_CONF
$portal_env_line
$xwayland_line
$layer_rule_line
exec_once = quicky-mango_stacking
# BEGIN QUICKY KEYBINDS (managed by Quicky Settings -> System)
$start_bind_line
bind=SUPER,d,spawn,quicky-mango_stacking ipc call bar toggleMenu launcher
$quick_bind_line
$audio_bind_line
bind=SUPER,Escape,spawn,quicky-mango_stacking ipc call bar toggleMenu settings
bind=SUPER,v,spawn,quicky-mango_stacking ipc call bar toggleMenu clipboard
$notif_bind_line
bind=SUPER,p,spawn,quicky-mango_stacking ipc call bar togglePower
bind=SUPER+SHIFT,s,spawn,quicky-mango_stacking screenshot
bind=SUPER,Tab,spawn,quicky-mango_stacking ipc call bar nextWorkspace
bind=SUPER+SHIFT,Tab,spawn,quicky-mango_stacking ipc call bar prevWorkspace
bind=CTRL+SHIFT,1,spawn,quicky-mango_stacking ipc call bar launchDock 1
bind=CTRL+SHIFT,2,spawn,quicky-mango_stacking ipc call bar launchDock 2
bind=CTRL+SHIFT,3,spawn,quicky-mango_stacking ipc call bar launchDock 3
bind=CTRL+SHIFT,4,spawn,quicky-mango_stacking ipc call bar launchDock 4
bind=CTRL+SHIFT,5,spawn,quicky-mango_stacking ipc call bar launchDock 5
bind=CTRL+SHIFT,6,spawn,quicky-mango_stacking ipc call bar launchDock 6
bind=CTRL+SHIFT,7,spawn,quicky-mango_stacking ipc call bar launchDock 7
bind=CTRL+SHIFT,8,spawn,quicky-mango_stacking ipc call bar launchDock 8
bind=CTRL+SHIFT,9,spawn,quicky-mango_stacking ipc call bar launchDock 9
# END QUICKY KEYBINDS
MANGO_CONF
  if (( ! mango_has_cfg_glob )); then
    printf '%s\n' "$theme_source_line" >>"$mango_quicky"
  fi
}
if [[ ! -f "$mango_quicky" ]]; then
  write_default_mango_quicky
  mango_changed=1
  ok_msg "Created mango_stacking config: $mango_quicky"
elif ! grep -Eq '^[[:space:]]*exec_once[[:space:]]*=.*quicky' "$mango_quicky" \
     && ! grep -Eq '^[[:space:]]*bind' "$mango_quicky"; then
  write_default_mango_quicky
  mango_changed=1
  ok_msg "Populated mango_stacking config: $mango_quicky"
else
  quicky_updated=0
  if grep -Eq '^[[:space:]]*exec_once[[:space:]]*=[[:space:]]*quicky(-mango)?([[:space:]]|$)' "$mango_quicky"; then
    tmp_mango="$(mktemp "${mango_quicky}.XXXXXX")"
    sed -E 's/^([[:space:]]*exec_once[[:space:]]*=[[:space:]]*)quicky(-mango)?([[:space:]]|$)/\1quicky-mango_stacking\3/' "$mango_quicky" >"$tmp_mango"
    mv -f "$tmp_mango" "$mango_quicky"
    tmp_mango=""
    mango_changed=1; quicky_updated=1
  fi
  if dedup_mango_lines "$mango_quicky" '^[[:space:]]*exec_once[[:space:]]*=[[:space:]]*quicky-mango_stacking([[:space:]]|$)'; then
    mango_changed=1; quicky_updated=1
  fi
  if ! grep -Eq 'dbus-update-activation-environment' "$mango_quicky"; then
    ensure_trailing_newline "$mango_quicky"
    printf '%s\n' "$portal_env_line" >>"$mango_quicky"
    mango_changed=1; quicky_updated=1
  fi
  if ! grep -Eq '^[[:space:]]*xwayland_persistence[[:space:]]*=[[:space:]]*0([[:space:]]|$)' "$mango_quicky"; then
    remove_mango_lines "$mango_quicky" '^[[:space:]]*xwayland_persistence[[:space:]]*=' || true
    ensure_trailing_newline "$mango_quicky"
    printf '%s\n' "$xwayland_line" >>"$mango_quicky"
    mango_changed=1; quicky_updated=1
  fi
  if ! grep -Fq "$layer_rule_line" "$mango_quicky"; then
    remove_mango_lines "$mango_quicky" '^[[:space:]]*layer_rule[[:space:]]*=.*layer_name:\^\(quicky\|quickshell\)-' || true
    ensure_trailing_newline "$mango_quicky"
    printf '%s\n' "$layer_rule_line" >>"$mango_quicky"
    mango_changed=1; quicky_updated=1
  fi
  if ! grep -q '^# BEGIN QUICKY KEYBINDS' "$mango_quicky"; then
    if ! grep -Eq 'toggleMenu[[:space:]]+start([[:space:]]|$)' "$mango_quicky"; then
      ensure_trailing_newline "$mango_quicky"
      printf '%s\n' "$start_bind_line" >>"$mango_quicky"
      mango_changed=1; quicky_updated=1
    fi
    if ! grep -Eq 'toggleMenu[[:space:]]+quickSettings([[:space:]]|$)' "$mango_quicky"; then
      ensure_trailing_newline "$mango_quicky"
      printf '%s\n' "$quick_bind_line" >>"$mango_quicky"
      mango_changed=1; quicky_updated=1
    fi
    if ! grep -Eq 'toggleAudio([[:space:]]|$)' "$mango_quicky"; then
      ensure_trailing_newline "$mango_quicky"
      printf '%s\n' "$audio_bind_line" >>"$mango_quicky"
      mango_changed=1; quicky_updated=1
    fi
    if ! grep -Eq 'toggleMenu[[:space:]]+notifications([[:space:]]|$)' "$mango_quicky"; then
      ensure_trailing_newline "$mango_quicky"
      printf '%s\n' "$notif_bind_line" >>"$mango_quicky"
      mango_changed=1; quicky_updated=1
    fi
  fi
  if (( mango_has_cfg_glob )); then
    if remove_mango_lines "$mango_quicky" "$theme_src_pat"; then
      mango_changed=1; quicky_updated=1
    fi
  else
    if ! grep -Eq "$theme_src_pat" "$mango_quicky"; then
      ensure_trailing_newline "$mango_quicky"
      printf '%s\n' "$theme_source_line" >>"$mango_quicky"
      mango_changed=1; quicky_updated=1
    elif dedup_mango_lines "$mango_quicky" "$theme_src_pat"; then
      mango_changed=1; quicky_updated=1
    fi
  fi
  if (( quicky_updated )); then
    ok_msg "Updated mango_stacking config: $mango_quicky"
  else
    ok_msg "mango_stacking config kept: $mango_quicky"
  fi
fi

if (( mango_has_cfg_glob )); then
  # config.conf already sources cfg/*.conf — remove redundant explicit sources to avoid keybind conflicts.
  remove_mango_lines "$mango_main" "$theme_src_pat" && mango_changed=1 || true
  remove_mango_lines "$mango_main" "$quicky_src_pat" && mango_changed=1 || true
  ok_msg "mango_stacking config already sources cfg/*.conf"
else
  # Remove any direct quicky-theme.conf source from config.conf (quicky-quickshell.conf sources it).
  if remove_mango_lines "$mango_main" "$theme_src_pat"; then
    mango_changed=1
  fi
  if [[ -f "$mango_main" ]] && grep -Eq "$quicky_src_pat" "$mango_main"; then
    if dedup_mango_lines "$mango_main" "$quicky_src_pat"; then
      mango_changed=1
      ok_msg "Removed duplicate source line for $mango_quicky in $mango_main"
    else
      ok_msg "mango_stacking config already sources $mango_quicky"
    fi
  else
    ensure_trailing_newline "$mango_main"
    printf '%s\n' "$source_line" >>"$mango_main"
    mango_changed=1
    ok_msg "Added '$source_line' to $mango_main"
  fi
fi
if (( mango_changed )) && command -v mmsg >/dev/null 2>&1 && [[ -n "${MANGO_INSTANCE_SIGNATURE:-}" ]]; then
  mmsg dispatch reload_config >/dev/null 2>&1 || mmsg -d reload_config >/dev/null 2>&1 || true
fi

# Migrate legacy <shell>/config.json + custom themes/*.json into the 1 user config file.
cfg_file="$USER_CFG_FILE"
mkdir -p "$(dirname "$cfg_file")"
if [[ ! -f "$cfg_file" && -f "$INSTALL_DIR/scripts/config-share.sh" ]]; then
  if bash "$INSTALL_DIR/scripts/config-share.sh" init "$INSTALL_DIR" "$cfg_file" "$old_root"; then
    ok_msg "Migrated existing settings & custom themes into $cfg_file"
  fi
fi

# Hardware-aware laptop feature defaults + liveNetwork enabled by default for Wi-Fi scanning.
if command -v python3 >/dev/null 2>&1; then
  python3 - "$cfg_file" "$IS_LAPTOP" <<'PY'
import json, os, sys
path, is_laptop = sys.argv[1], sys.argv[2] == "1"
data = {}
existed = os.path.isfile(path)
if existed:
    try:
        with open(path, "r", encoding="utf-8") as f:
            loaded = json.load(f)
            if isinstance(loaded, dict):
                data = loaded
    except Exception:
        sys.exit(0)
changed = False
ver = int(data.get("schemaVersion") or 0) if isinstance(data.get("schemaVersion"), (int, float)) else 0
if existed and ver < 4:
    if not is_laptop and isinstance(data.get("statusItems"), list):
        filtered = [x for x in data["statusItems"] if x not in ("battery", "brightness")]
        if filtered != data["statusItems"]:
            data["statusItems"] = filtered
            changed = True
    has_layouts = any(isinstance(data.get(k), list) for k in ("layoutLeft", "layoutCenter", "layoutRight"))
    if ver >= 3 or not has_layouts:
        data["schemaVersion"] = 4
        changed = True
elif not existed:
    data["schemaVersion"] = 1
    data["liveNetwork"] = True
    if is_laptop:
        data["statusItems"] = ["clipboard", "bluetooth", "brightness", "network", "volume", "battery"]
    else:
        data["statusItems"] = ["clipboard", "bluetooth", "network", "volume"]
    changed = True
if existed and data.get("liveNetwork") is not True and ver < 6:
    data["liveNetwork"] = True
    changed = True
if changed:
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=4)
        f.write("\n")
    os.replace(tmp, path)
PY
fi

# Weather location (opt-in IP geolocation or manual location; skipped with --yes / non-TTY).
if (( ! YES )) && [[ -t 0 ]] && ! grep -q '"weatherAutoLocation"' "$cfg_file" 2>/dev/null; then
  echo
  info "Weather widget (Calendar menu — privacy-first, off by default):"
  weather_auto="false"
  weather_loc=""
  if ask_yn "Allow automatic IP geolocation for weather?" "n"; then
    weather_auto="true"
  else
    if IFS= read -r -p "  ${C_BOLD}${SYM_ARROW}${C_RESET} Location ${C_DIM}(e.g. /Europe/Romania/Bucharest or London; blank to skip)${C_RESET}: " weather_loc; then
      weather_loc="$(trim "$weather_loc")"
    else
      weather_loc=""
    fi
  fi
  if command -v python3 >/dev/null 2>&1; then
    python3 - "$cfg_file" "$weather_auto" "$weather_loc" <<'PY'
import json, os, sys
path, auto_s, loc = sys.argv[1], sys.argv[2], sys.argv[3]
data = {}
if os.path.isfile(path):
    try:
        with open(path, "r", encoding="utf-8") as f:
            loaded = json.load(f)
            if isinstance(loaded, dict):
                data = loaded
    except Exception:
        pass
data["weatherAutoLocation"] = (auto_s == "true")
data["weatherLocation"] = loc
os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
tmp = path + ".tmp"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=4)
    f.write("\n")
os.replace(tmp, path)
PY
  elif command -v jq >/dev/null 2>&1; then
    tmp_cfg="$(mktemp "$(dirname "$cfg_file")/.config.XXXXXX")"
    if [[ -f "$cfg_file" ]]; then
      if jq --argjson auto "$weather_auto" --arg loc "$weather_loc" \
        '.weatherAutoLocation = $auto | .weatherLocation = $loc' "$cfg_file" >"$tmp_cfg"; then
        mv -f "$tmp_cfg" "$cfg_file"
      fi
    else
      if jq -n --argjson auto "$weather_auto" --arg loc "$weather_loc" \
        '{weatherAutoLocation: $auto, weatherLocation: $loc}' >"$tmp_cfg"; then
        mv -f "$tmp_cfg" "$cfg_file"
      fi
    fi
    rm -f "$tmp_cfg" 2>/dev/null || true
    tmp_cfg=""
  elif [[ ! -f "$cfg_file" ]]; then
    esc_loc="${weather_loc//\\/\\\\}"
    esc_loc="${esc_loc//\"/\\\"}"
    printf '{\n    "weatherAutoLocation": %s,\n    "weatherLocation": "%s"\n}\n' "$weather_auto" "$esc_loc" >"$cfg_file"
  fi
fi

# Quicky Login Manager (greetd): ask user whether to replace their default login manager.
greeter_script="$INSTALL_DIR/scripts/install-greeter.sh"
if [[ -f "$greeter_script" ]]; then
  g_flags=()
  (( YES )) && g_flags+=(--yes)
  if (( INSTALL_GREETER )); then
    echo
    info "Setting up Quicky Login Manager (greetd)..."
    bash "$greeter_script" --install "$INSTALL_DIR" "$CURRENT_USER" "${g_flags[@]+"${g_flags[@]}"}" \
      || warn "Greeter setup failed; retry later with 'quicky-mango_stacking greeter'."
  elif (( UPDATE_MODE )) && [[ -d "${GREETER_ROOT:-}/usr/share/quicky-greeter" ]]; then
    if bash "$greeter_script" --needs-update "$INSTALL_DIR"; then
      if [[ -t 0 ]] && (( ! YES )); then
        echo
        if ask_yn "Quicky Login Manager files changed — update system greeter files now?" "y"; then
          bash "$greeter_script" --update-files "$INSTALL_DIR" "$CURRENT_USER" \
            || warn "Could not update greeter files; run 'quicky-mango_stacking greeter' to retry."
        fi
      elif (( YES )) && { [[ -n "${GREETER_ROOT:-}" ]] || sudo -n true 2>/dev/null; }; then
        info "Updating Quicky Login Manager system files..."
        bash "$greeter_script" --update-files "$INSTALL_DIR" "$CURRENT_USER" \
          || warn "Could not update greeter files; run 'quicky-mango_stacking greeter' to retry."
      else
        info "Quicky Login Manager files changed; run 'quicky-mango_stacking greeter' to refresh system greeter files."
      fi
    fi
  elif (( ! YES && ! UPDATE_MODE )) && [[ -t 0 ]]; then
    echo
    info "Quicky Login Manager (greetd):"
    detected_dms=()
    while IFS= read -r dm; do
      [[ -n "$dm" ]] && detected_dms+=("$dm")
    done < <(bash "$greeter_script" --detect-only 2>/dev/null || true)
    if (( ${#detected_dms[@]} > 0 )); then
      printf '     %sDetected login manager(s):%s %s %s(will be disabled automatically)%s\n' \
        "$C_YELLOW" "$C_RESET" "${detected_dms[*]}" "$C_DIM" "$C_RESET"
    else
      printf '     %sNo competing login manager currently enabled.%s\n' "$C_DIM" "$C_RESET"
    fi
    printf '     %sInstalls greetd + Quicky blurred-wallpaper login screen synced to your theme%s\n' "$C_DIM" "$C_RESET"
    printf '     %s(takes effect on next reboot; does not close your current session).%s\n' "$C_DIM" "$C_RESET"
    if ask_yn "Replace your default login manager with Quicky Login Manager (greetd)?" "n"; then
      bash "$greeter_script" --install "$INSTALL_DIR" "$CURRENT_USER" \
        || warn "Greeter setup failed; retry later with 'quicky-mango_stacking greeter'."
    else
      info "Kept your existing login manager (you can switch anytime with 'quicky-mango_stacking greeter')."
    fi
  fi
fi

# Remove downloaded source folder only after every install step has succeeded.
removed_src=0
if (( will_remove_src )); then
  info "Removing downloaded source folder: $SRC"
  cd "$HOME"
  rm -rf "$SRC"
  removed_src=1
fi

# Auto-start (or restart) Quicky (Mango Stacking) ONLY inside a mango_stacking Wayland session.
is_mango_stacking_session() {
  [[ -n "${WAYLAND_DISPLAY:-}" && "${XDG_SESSION_TYPE:-}" != "tty" ]] || return 1
  if [[ -n "${MANGO_QS_SOCKET:-}" ]]; then
    return 0
  fi
  local desktop_env="${XDG_SESSION_DESKTOP:-}:${DESKTOP_SESSION:-}"
  local desktop_lower="${desktop_env,,}"
  if [[ "$desktop_lower" == *mango_stacking* || "$desktop_lower" == *mango-stacking* ]]; then
    return 0
  fi
  if command -v pgrep >/dev/null 2>&1 && pgrep -u "$(id -u)" -x mango_stacking >/dev/null 2>&1; then
    return 0
  fi
  return 1
}

if is_mango_stacking_session; then
  if command -v qs >/dev/null 2>&1; then
    legacy_quicky_dir="$CFG_HOME/quickshell/quicky"
    real_legacy_quicky="$(readlink -f "$legacy_quicky_dir" 2>/dev/null || echo "$legacy_quicky_dir")"
    killed=0
    qs kill -p "$INSTALL_DIR" >/dev/null 2>&1 && killed=1 || true
    if [[ -d "$legacy_quicky_dir" && "$real_legacy_quicky" != "$real_dst" ]]; then
      qs kill -p "$legacy_quicky_dir" >/dev/null 2>&1 && killed=1 || true
    fi
    if (( killed )); then
      my_uid="$(id -u)"
      for _ in 1 2 3 4 5 6 7 8 9 10; do
        still_up=0
        for pid_dir in /proc/[0-9]*; do
          [[ -r "$pid_dir/comm" && -r "$pid_dir/cmdline" ]] || continue
          [[ "$(stat -c %u "$pid_dir" 2>/dev/null || true)" == "$my_uid" ]] || continue
          read -r comm <"$pid_dir/comm" 2>/dev/null || continue
          [[ "$comm" == "qs" || "$comm" == "quickshell" ]] || continue
          while IFS= read -r -d '' arg; do
            if [[ "$arg" == "$INSTALL_DIR" || "$arg" == "$INSTALL_DIR/"* \
               || "$arg" == "$real_dst" || "$arg" == "$real_dst/"* ]]; then
              still_up=1; break
            fi
            if [[ -d "$legacy_quicky_dir" && "$real_legacy_quicky" != "$real_dst" ]]; then
              if [[ "$arg" == "$legacy_quicky_dir" || "$arg" == "$legacy_quicky_dir/"* \
                 || "$arg" == "$real_legacy_quicky" || "$arg" == "$real_legacy_quicky/"* ]]; then
                still_up=1; break
              fi
            fi
          done <"$pid_dir/cmdline" 2>/dev/null || true
          (( still_up )) && break
        done
        (( ! still_up )) && break
        sleep 0.15
      done
      info "Restarting quicky-mango_stacking in the background..."
    else
      info "Starting quicky-mango_stacking in the background..."
    fi
    if (cd "$INSTALL_DIR" && QUICKY_VARIANT="$VARIANT" QUICKY_CONFIG="$USER_CFG_FILE" qs -p "$INSTALL_DIR" -d </dev/null >/dev/null 2>&1); then
      ok_msg "Quicky (Mango Stacking) is now running in the background."
    else
      warn "Could not start quicky-mango_stacking automatically; run 'quicky-mango_stacking' to see logs."
    fi
  fi
else
  info "Not inside a mango_stacking session — quicky-mango_stacking will start automatically on your next mango_stacking session."
fi

# ── Completion card ─────────────────────────────────────────────
rule="$(hr_line 64)"
echo
printf '%s%s%s%s%s\n' "$C_GREEN" "$BOX_TL" "$rule" "$BOX_TR" "$C_RESET"
box_line "$C_GREEN" "$C_GREEN$C_BOLD" "$SYM_OK  Quicky (Mango Stacking) installed successfully!" 64
printf '%s%s%s%s%s\n' "$C_GREEN" "$BOX_BL" "$rule" "$BOX_BR" "$C_RESET"
echo
printf '  %sCommands:%s\n' "$C_BOLD" "$C_RESET"
printf '    %s%-37s%s %s\n' "$C_CYAN" "quicky"                                "$C_RESET" "session-aware dispatcher (mango_stacking / mango)"
printf '    %s%-37s%s %s\n' "$C_CYAN" "quicky-mango_stacking"                 "$C_RESET" "start in foreground (Ctrl+C stops it)"
printf '    %s%-37s%s %s\n' "$C_CYAN" "quicky-mango_stacking -d"              "$C_RESET" "start in background (stop with: quicky-mango_stacking kill)"
printf '    %s%-37s%s %s\n' "$C_CYAN" "quicky-mango_stacking update"          "$C_RESET" "pull updates (mango_stacking), install, and restart"
printf '    %s%-37s%s %s\n' "$C_CYAN" "quicky-mango_stacking log -f"          "$C_RESET" "follow live logs"
printf '    %s%-37s%s %s\n' "$C_CYAN" "quicky-mango_stacking screenshot"      "$C_RESET" "frozen region screenshot (region|copy|full|all|window|edit)"
printf '    %s%-37s%s %s\n' "$C_CYAN" "quicky-mango_stacking greeter"         "$C_RESET" "set up Quicky Login Manager with greetd (--disable to turn off)"
printf '    %s%-37s%s %s\n' "$C_CYAN" "quicky-mango_stacking greeter-preview" "$C_RESET" "preview the login screen safely (Esc to close)"
printf '    %s%-37s%s %s\n' "$C_CYAN" "quicky-mango_stacking uninstall"       "$C_RESET" "remove Quicky (Mango Stacking), hooks & unused shared files"
printf '    %s%-37s%s %s\n' "$C_CYAN" "quicky-mango_stacking export [file]"   "$C_RESET" "export 1 shareable config.json (settings + custom themes)"
printf '    %s%-37s%s %s\n' "$C_CYAN" "quicky-mango_stacking import <file>"   "$C_RESET" "import a shared config.json & live-reload Quicky"
printf '    %s%-37s%s %s\n' "$C_CYAN" "quicky-mango_stacking files"           "$C_RESET" "print key shell, config & greeter paths (also: quicky files)"
printf '    %s%-37s%s %s\n' "$C_CYAN" "quicky-mango_stacking help"            "$C_RESET" "show TUI command, IPC & keybind reference"
echo
printf '  %smango_stacking keybinds%s %s(%s)%s:\n' "$C_BOLD" "$C_RESET" "$C_DIM" "$mango_quicky" "$C_RESET"
printf '    Super (start menu) | Super+Tab (workspaces) | Super+D (launcher) | Super+A (quick settings)\n'
printf '    Super+Ctrl+V (audio) | Super+V (clipboard) | Super+Escape (settings) | Super+P (power)\n'
printf '    Super+Shift+S (screenshot) | Super+H (notifications) | Ctrl+Shift+1..9 (dock apps)\n'
echo
printf '  %sNotes:%s\n' "$C_BOLD" "$C_RESET"
printf '    %s Stop other bars or notification daemons (mako, dunst, waybar) first.\n' "$SYM_BULLET"
printf '    %s All settings & custom themes live in 1 shareable file: %s\n' "$SYM_BULLET" "$USER_CFG_FILE"
printf '    %s Coexists cleanly with quicky-mango (separate dirs/configs + shared dispatcher/greeter).\n' "$SYM_BULLET"
if [[ ( "$installed_bin" == "$HOME/.local/bin/quicky-mango_stacking" || "$installed_disp" == "$HOME/.local/bin/quicky" ) && ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
  warn "Add \$HOME/.local/bin to your PATH to run 'quicky-mango_stacking' / 'quicky' from anywhere."
fi
if (( removed_src )); then
  info "Note: $SRC was removed; run 'cd' if your shell is still inside it."
fi
echo
