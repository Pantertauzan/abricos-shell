#!/usr/bin/env bash
# Abricos (Quickshell bar for Wayfire) — interactive installer for Arch-based systems.
#
# What it does:
#   1. Scans system hardware and checks required/optional dependencies (already-installed
#      packages are ignored; NVIDIA-only tools are auto-skipped when not needed).
#   2. Explains every change it will make and asks for your confirmation before installing
#      missing packages or modifying files.
#   3. Installs into ~/.config/quickshell/abricos-wayfire (isolated from other variants,
#      preserving ~/.config/abricos/wayfire/config.json & custom themes), installs the
#      `abricos-wayfire` launcher plus the shared session-aware `abricos` dispatcher,
#      configures wayfire-portals.conf and wayfire.ini, and cleans up.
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
#   bash install.sh -y, --yes       non-interactive: auto-accept missing deps and installation
#   bash install.sh --update        update mode (used by `abricos-wayfire update`; skips file re-confirm)
#   bash install.sh --greeter       also set up Abricos Login Manager (greetd) non-interactively
#   bash install.sh --no-color      disable ANSI colors
#   INSTALL_DIR=/other/path bash install.sh     install somewhere else

set -eEuo pipefail

# ── Globals & cleanup traps ─────────────────────────────────────
VARIANT="wayfire"
CLI_NAME="abricos-wayfire"
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CURRENT_USER="${USER:-$(id -un)}"
CFG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
INSTALL_DIR="${INSTALL_DIR:-$CFG_HOME/quickshell/abricos-wayfire}"
USER_CFG_FILE="${ABRICOS_CONFIG:-$CFG_HOME/abricos/wayfire/config.json}"
BIN_DIR="${BIN_DIR:-/usr/local/bin}"
MARKER=".abricos-shell"      # marks a folder created by this installer

# Normalize trailing slashes (without turning "/" into "").
[[ "$INSTALL_DIR" != "/" ]] && INSTALL_DIR="${INSTALL_DIR%/}"
[[ "$BIN_DIR" != "/" ]] && BIN_DIR="${BIN_DIR%/}"

tmp_bin=""
tmp_disp=""
stage_dir=""
tmp_cfg=""

cleanup() {
  [[ -n "$tmp_bin" ]] && rm -f "$tmp_bin" 2>/dev/null || true
  [[ -n "$tmp_disp" ]] && rm -f "$tmp_disp" 2>/dev/null || true
  [[ -n "$stage_dir" ]] && rm -rf "$stage_dir" 2>/dev/null || true
  [[ -n "$tmp_cfg" ]] && rm -f "$tmp_cfg" 2>/dev/null || true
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

for arg in "$@"; do
  case "$arg" in
    --check) MODE="check" ;;
    --required) WITH_OPT=0 ;;
    --all) WITH_OPT=1 ;;
    --deps-only) COPY_FILES=0 ;;
    --keep-source) KEEP_SRC=1 ;;
    --restart) ;; # accepted for compatibility with older wrappers (Wayfire sessions always restart)
    --rebuild) MODE="rebuild" ;;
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

matches_install_dir() {
  local cmd_str="$1" dir_norm="${INSTALL_DIR%/}"
  [[ -n "$dir_norm" ]] || return 1
  case " $cmd_str " in
    *" $dir_norm "*|*" $dir_norm/"*|*"=$dir_norm "*|*"=$dir_norm/"*) return 0 ;;
  esac
  return 1
}

has_pixdecor() {
  local xdg_data="${XDG_DATA_HOME:-$HOME/.local/share}"
  local c
  for c in \
    "/usr/lib/wayfire/libpixdecor.so" \
    "/usr/lib64/wayfire/libpixdecor.so" \
    "/usr/local/lib/wayfire/libpixdecor.so" \
    "$xdg_data/wayfire/plugin-manager/lib/wayfire/libpixdecor.so" \
    "$xdg_data/wayfire/plugin-manager/lib64/wayfire/libpixdecor.so"; do
    [[ -f "$c" ]] && return 0
  done
  return 1
}

install_pixdecor() {
  if has_pixdecor; then
    ok_msg "Wayfire pixdecor plugin is already installed."
    return 0
  fi
  if ! command -v wayfire >/dev/null 2>&1; then
    warn "Wayfire is not installed yet — skipping pixdecor build."
    return 1
  fi

  local build_deps=(git meson ninja glm gtk4 pkgconf)
  local missing_build=()
  local dep
  for dep in "${build_deps[@]}"; do
    have_pkg "$dep" || missing_build+=("$dep")
  done

  # Prefer AUR package when user is on wayfire-git and has yay/paru (no manual build needed).
  if [[ "$PM_NAME" != "pacman" ]] && have_pkg wayfire-git; then
    info "Installing pixdecor via $PM_NAME (wayfire-plugin-pixdecor-git)..."
    if "${PM[@]}" wayfire-plugin-pixdecor-git; then
      refresh_pkg_cache
      if has_pixdecor; then
        ok_msg "Installed Wayfire pixdecor plugin (wayfire-plugin-pixdecor-git)."
        return 0
      fi
    fi
  fi

  if (( ${#missing_build[@]} > 0 )); then
    info "Installing pixdecor build dependencies: ${missing_build[*]}"
    if [[ "$PM_NAME" == "pacman" ]] && ! command -v sudo >/dev/null 2>&1; then
      warn "sudo is unavailable; install ${missing_build[*]} manually to build pixdecor."
      return 1
    fi
    "${PM[@]}" "${missing_build[@]}" || {
      warn "Could not install pixdecor build dependencies (${missing_build[*]})."
      return 1
    }
    refresh_pkg_cache
  fi

  # Wayfire 0.11+ official plugin manager (installs cleanly into $XDG_DATA_HOME/wayfire/plugin-manager).
  if command -v wayfire-plugin >/dev/null 2>&1; then
    info "Installing pixdecor via wayfire-plugin (https://github.com/soreau/pixdecor)..."
    if wayfire-plugin install https://github.com/soreau/pixdecor; then
      if has_pixdecor; then
        ok_msg "Installed Wayfire pixdecor plugin via wayfire-plugin."
        return 0
      fi
    fi
    warn "wayfire-plugin install failed; trying direct meson/ninja build..."
  fi

  local tmp_pd=""
  tmp_pd="$(mktemp -d "${TMPDIR:-/tmp}/abricos-pixdecor.XXXXXX")"
  info "Cloning and building pixdecor from https://github.com/soreau/pixdecor ..."
  if git clone --depth 1 https://github.com/soreau/pixdecor.git "$tmp_pd/pixdecor" \
    && meson setup "$tmp_pd/build" "$tmp_pd/pixdecor" --prefix=/usr \
    && ninja -C "$tmp_pd/build" \
    && { [[ -w /usr/lib/wayfire ]] && ninja -C "$tmp_pd/build" install || sudo ninja -C "$tmp_pd/build" install; }; then
    rm -rf "$tmp_pd"
    if has_pixdecor; then
      ok_msg "Built and installed Wayfire pixdecor plugin to /usr."
      return 0
    fi
  fi
  rm -rf "$tmp_pd"
  warn "Could not build pixdecor automatically (requires Wayfire >= 0.11 headers). Abricos will still theme built-in [decoration] titlebars."
  return 1
}

# ── Dependencies list ───────────────────────────────────────────
# kind | command to look for | package | what it is used for
# kind: req = required, pw = required when using PipeWire, opt = optional,
#       nv = NVIDIA GPU only, bt = Bluetooth daemon/tools (auto-installed if absent),
#       net_nm / net_iwd = auto-selected Wi-Fi daemon when none is active,
#       alt = optional fallback when native PulseAudio (without PipeWire) is used
# command "-" = check the package itself instead of a command
DEPS=(
  "req|qs|quickshell|the shell runtime (>= 0.3.0)"
  "req|-|qt6-declarative|QML engine"
  "req|-|qt6-svg|SVG icons"
  "req|-|xkeyboard-config|keyboard layouts (us, ro, ru ...; configure in wayfire.ini [input])"
  "req|wayfire|-|Wayfire Wayland compositor"
  "req|python3|python|Wayfire config & keybind sync (wayfire.ini)"
  "req|loginctl|systemd|lock session"
  "req|systemctl|systemd|suspend / reboot / shutdown"
  "req|udisksctl|udisks2|automatic USB storage mounting (udisks2 daemon)"
  "req|-|xdg-desktop-portal|XDG desktop portal service (screensharing for Discord & browsers; kept on uninstall)"
  "req|-|xdg-desktop-portal-wlr|wlroots screen capture portal for Wayfire (wayfire-portals.conf; kept on uninstall)"
  "req|wpctl|wireplumber|volume + mic control on PipeWire"
  "pw|-|pipewire-audio|PipeWire BlueZ5 SPA audio plugin (required for Bluetooth audio outputs)"
  "pw|pactl|pipewire-pulse|PipeWire PulseAudio layer + per-application audio controls"
  "alt|pactl|libpulse|volume + mic control on native PulseAudio (fallback for wpctl)"
  "alt|-|pulseaudio-bluetooth|Bluetooth audio module on native PulseAudio"
  "net_nm|nmcli|networkmanager|Wi-Fi + Ethernet daemon (auto-selected when no Wi-Fi daemon is active)"
  "net_iwd|iwctl|iwd|Wi-Fi daemon alongside systemd-networkd / dhcpcd"
  "nv|nvidia-smi|nvidia-utils|GPU usage badge (NVIDIA)"
  "opt|wl-paste|wl-clipboard|RAM-only clipboard manager + screenshot copy (text + images)"
  "opt|notify-send|libnotify|screenshot notifications + \"Send a test notification\" button"
  "opt|grim|grim|screenshots (abricos-wayfire screenshot)"
  "opt|slurp|slurp|region selection for screenshots (abricos-wayfire screenshot)"
  "opt|hyprpicker|hyprpicker|freeze screen during region screenshot (official Arch extra alternative to wayfreeze)"
  "bt|-|bluez|Bluetooth daemon over DBus (auto-installed if absent; needs bluetooth.service)"
  "bt|bluetoothctl|bluez-utils|Bluetooth pairing & A2DP audio profile agent (auto-installed if absent)"
  "opt|-|noto-fonts|default font (Noto Sans)"
  "opt|fc-list|fontconfig|font list in Settings -> Size (hides bitmap and non-Latin fonts)"
  "opt|cava|cava|audio visualizer in the Spotify popup & widget"
  "opt|swaybg|swaybg|desktop wallpaper switcher in the Start Menu Theme tab"
  "opt|curl|curl|weather forecast (Calendar) + abricos-wayfire update"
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

# Guard against running a stray copy of install.sh outside the actual abricos-shell tree.
if [[ "$MODE" != "rebuild" ]] && (( COPY_FILES )); then
  if [[ ! -f "$SRC/shell.qml" || ! -d "$SRC/bar" || ! -d "$SRC/services" ]]; then
    die "Source directory '$SRC' does not look like abricos-shell (missing shell.qml / bar / services)."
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
  print_banner "Abricos (Wayfire)  -  Quickshell Rebuild" "Rebuilding quickshell against your current Qt libraries"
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

detect_nvidia() {
  local f val=""
  for f in /sys/bus/pci/devices/*/vendor; do
    [[ -r "$f" ]] || continue
    read -r val < "$f" 2>/dev/null || continue
    [[ "$val" == "0x10de" ]] && return 0
  done
  return 1
}

if detect_nvidia; then HAS_NVIDIA=1; else HAS_NVIDIA=0; fi
if command -v wpctl >/dev/null 2>&1; then HAS_WPCTL=1; else HAS_WPCTL=0; fi
if command -v pactl >/dev/null 2>&1; then HAS_PACTL=1; else HAS_PACTL=0; fi
NATIVE_PA_ONLY=0
if (( HAS_PACTL && ! HAS_WPCTL )) && ! have_pkg pipewire; then
  NATIVE_PA_ONLY=1
fi

# Detect active/enabled Wi-Fi & network daemons so Abricos works alongside the existing stack.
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

wayfire_ini="$CFG_HOME/wayfire/wayfire.ini"
portal_user_conf="$CFG_HOME/xdg-desktop-portal/wayfire-portals.conf"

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
  print_banner "Abricos (Wayfire)  -  System & Dependency Check" "Dry-run mode: inspecting system without making changes"
elif (( UPDATE_MODE )); then
  print_banner "Abricos (Wayfire)  -  Updater" "Updating your Abricos Quickshell bar for Wayfire"
else
  print_banner "Abricos (Wayfire)  -  Quickshell Bar for Wayfire" "Interactive installer for Arch-based Linux"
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

printf '  %s%-14s%s %s\n' \
  "$C_DIM" "Variant:" "$C_RESET" "$VARIANT  (Wayfire)"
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
  printf '  %s%-14s%s %s %s(+ shared %s dispatcher)%s\n' \
    "$C_DIM" "Launcher:" "$C_RESET" "$BIN_DIR/$CLI_NAME" "$C_DIM" "$BIN_DIR/abricos" "$C_RESET"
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
  if [[ "$cmd" == "-" ]]; then
    have_pkg "$pkg" && ok=1
  else
    command -v "$cmd" >/dev/null 2>&1 && ok=1
  fi

  skip_reason=""
  if (( ! ok )); then
    case "$kind" in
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
  elif [[ "$kind" == "req" || "$kind" == "pw" || "$kind" == "bt" || "$kind" == "net_nm" || "$kind" == "net_iwd" ]]; then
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
      nv)      note=" ${C_DIM}[optional, NVIDIA]${C_RESET}" ;;
      *)       note="" ;;
    esac
  fi
  printf '  %s%s%s%s%-17s %-23s %s%s\n' "$st_color" "$st_sym" "$C_RESET" "$SYM_GAP" "$cmd" "$pkg" "$desc" "$note"
done

PIXDECOR_INSTALLED=0
if has_pixdecor; then
  PIXDECOR_INSTALLED=1
  printf '  %s%s%s%s%-17s %-23s %s\n' "$C_GREEN" "$SYM_OK" "$C_RESET" "$SYM_GAP" "libpixdecor.so" "pixdecor" "Wayfire themed window titlebars & rounded corners"
else
  printf '  %s%s%s%s%-17s %-23s %s %s[optional, Wayfire plugin]%s\n' "$C_YELLOW" "$SYM_OPT" "$C_RESET" "$SYM_GAP" "libpixdecor.so" "pixdecor" "Wayfire themed window titlebars & rounded corners" "$C_DIM" "$C_RESET"
fi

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

if (( ! PIXDECOR_INSTALLED && WITH_OPT )); then
  printf '  %s%d. Wayfire pixdecor:%s Install pixdecor decorator plugin for matching window titlebar colors.\n' \
    "$C_BOLD" "$step_n" "$C_RESET"
  (( ++step_n ))
fi

if (( COPY_FILES )); then
  if [[ "$real_src" == "$real_dst" ]]; then
    printf '  %s%d. Shell files:%s Already running from %s (nothing to copy).\n' \
      "$C_BOLD" "$step_n" "$C_RESET" "$INSTALL_DIR"
  elif [[ -d "$INSTALL_DIR" && -e "$INSTALL_DIR/$MARKER" ]]; then
    printf '  %s%d. Shell files:%s Update %s in place (keeps %s & custom themes/*.json).\n' \
      "$C_BOLD" "$step_n" "$C_RESET" "$INSTALL_DIR" "$USER_CFG_FILE"
  elif [[ -d "$INSTALL_DIR" && ! -L "$INSTALL_DIR" ]]; then
    printf '  %s%d. Shell files:%s Back up existing %s to .bak-<timestamp>, then install there.\n' \
      "$C_BOLD" "$step_n" "$C_RESET" "$INSTALL_DIR"
  else
    printf '  %s%d. Shell files:%s Install into %s.\n' \
      "$C_BOLD" "$step_n" "$C_RESET" "$INSTALL_DIR"
  fi
  (( ++step_n ))

  printf '  %s%d. Launcher CLI:%s Install %s%s%s + shared %sabricos%s dispatcher to %s (fallback ~/.local/bin).\n' \
    "$C_BOLD" "$step_n" "$C_RESET" "$C_BOLD" "$CLI_NAME" "$C_RESET" "$C_BOLD" "$C_RESET" "$BIN_DIR"
  (( ++step_n ))

  printf '  %s%d. Wayfire config:%s Configure %s (plugins, autostart, keybinds, titlebar theme) and %s.\n' \
    "$C_BOLD" "$step_n" "$C_RESET" "$wayfire_ini" "$portal_user_conf"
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
      warn "Detected Quickshell ${BASH_REMATCH[1]}.${BASH_REMATCH[2]}; Abricos requires >= 0.3.0."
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
        a|all)          chosen_pkgs=("${cand_all[@]}"); break ;;
        r|req|required) chosen_pkgs=("${cand_req[@]}"); break ;;
        s|skip)         chosen_pkgs=(); info "Skipping dependency installation."; break ;;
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
        y|yes)         chosen_pkgs=("${cand_all[@]}"); break ;;
        s|skip)        chosen_pkgs=(); info "Skipping dependency installation."; break ;;
        q|quit|cancel)
          info "Installation cancelled. No changes were made."
          exit 0
          ;;
        *) warn "Please enter 'y' (yes), 's' (skip), or 'q' (cancel)." ;;
      esac
    done
  fi
fi

# ── Consent 2: Proceed with file & Wayfire installation ─────────
if (( COPY_FILES && ! UPDATE_MODE && ! YES )); then
  echo
  if ! ask_yn "Proceed with installing Abricos (Wayfire) according to the plan above?" "n"; then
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
      if (( ! YES )) && ! ask_yn "Continue installing Abricos files anyway?" "n"; then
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

# ── Wayfire pixdecor plugin (matching themed window titlebars) ──
if (( ! PIXDECOR_INSTALLED && WITH_OPT )) && command -v wayfire >/dev/null 2>&1; then
  want_pixdecor=0
  if (( YES )); then
    want_pixdecor=1
  elif (( ! UPDATE_MODE )) && [[ -t 0 ]]; then
    echo
    if ask_yn "Install Wayfire pixdecor plugin for matching window titlebars?" "y"; then
      want_pixdecor=1
    else
      info "Skipping pixdecor (Abricos will still theme built-in Wayfire [decoration] titlebars)."
    fi
  fi
  if (( want_pixdecor )); then
    if install_pixdecor; then
      PIXDECOR_INSTALLED=1
    fi
  fi
fi

# ── Services & Quickshell runtime check ─────────────────────────
if [[ -d /run/systemd/system ]]; then
  if have_pkg bluez && ! systemctl is-active --quiet bluetooth 2>/dev/null; then
    if (( YES )) || { [[ -t 0 ]] && ask_yn "Enable and start bluetooth.service now?" "y"; }; then
      was_bt_enabled=0
      systemctl is-enabled --quiet bluetooth 2>/dev/null && was_bt_enabled=1
      if sudo systemctl enable --now bluetooth; then
        (( ! was_bt_enabled )) && newly_enabled_svcs+=("bluetooth.service")
        ok_msg "Enabled and started bluetooth.service"
      else
        warn "Could not enable bluetooth.service."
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
    warn "Detected Quickshell ${BASH_REMATCH[1]}.${BASH_REMATCH[2]}; Abricos requires Quickshell >= 0.3.0."
  fi
else
  warn "'qs' (quickshell) is not installed yet — '$CLI_NAME' will need quickshell before it can launch."
fi

if (( ! COPY_FILES )); then
  echo
  ok_msg "Dependency setup complete (--deps-only)."
  exit 0
fi

# ── Step 3: Files & Launcher ────────────────────────────────────
section "3/4" "Installing Files & Launcher"

# Capture repo metadata BEFORE any cleanup.
repo_url="${ABRICOS_REPO:-https://github.com/Pantertauzan/abricos-shell}"
repo_url="${repo_url%.git}"
repo_branch="${ABRICOS_BRANCH:-$(git -C "$SRC" rev-parse --abbrev-ref HEAD 2>/dev/null || true)}"
[[ -z "$repo_branch" || "$repo_branch" == "HEAD" ]] && repo_branch="wayfire"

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
    warn "Existing non-abricos Quickshell config found; moving it to $backup"
    mv "$INSTALL_DIR" "$backup"
  fi

  if [[ -d "$INSTALL_DIR" ]]; then
    # Previous install of this variant: update files atomically in place (never rm -rf before copy,
    # so a live Quickshell hot-reload never sees missing bar/Bar.qml mid-install).
    info "Updating $INSTALL_DIR (config.json and custom themes/*.json are kept)"
  else
    info "Installing to $INSTALL_DIR"
    mkdir -p "$INSTALL_DIR"
  fi

  mkdir -p "$(dirname "$INSTALL_DIR")"
  stage_dir="$(mktemp -d "$(dirname "$INSTALL_DIR")/.abricos-wayfire-stage.XXXXXX")"
  tar -C "$SRC" --exclude=./.git --exclude=./.gitignore --exclude=./.claude \
      --exclude=./config.json --exclude=./config.json.tmp \
      --exclude=./.abricos-shell --exclude=./.abricos-manifest -cf - . \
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
    [[ "$rel" == "config.json" || "$rel" == "$MARKER" || "$rel" == ".abricos-manifest" || "$rel" == themes/*.json ]] && continue
    [[ -z "${keep_files[$rel]+x}" ]] && rm -f "$INSTALL_DIR/$rel"
  done < <(cd "$INSTALL_DIR" && find . -type f -print0)
  rm -f "$INSTALL_DIR/themes/abricos-sky.json" "$INSTALL_DIR/themes/abricos-warm.json"
  find "$INSTALL_DIR" -mindepth 1 -type d -empty -delete
  rm -rf "$stage_dir"
  stage_dir=""
  ok_msg "Shell files installed to $INSTALL_DIR"
fi

# Persist exact packages, transitive dependencies, & systemd services installed/enabled by Abricos
# for clean uninstall. Screen-sharing portals and Wayfire are intentionally excluded so they remain
# on the system even if Abricos is uninstalled.
manifest_file="$INSTALL_DIR/.abricos-manifest"
touch "$manifest_file"
for p in "${newly_installed_pkgs[@]+"${newly_installed_pkgs[@]}"}"; do
  case "$p" in
    xdg-desktop-portal|xdg-desktop-portal-*|wayfire|wf-config) continue ;;
  esac
  grep -qx "PKG=$p" "$manifest_file" 2>/dev/null || printf 'PKG=%s\n' "$p" >>"$manifest_file"
done
for d in "${newly_installed_deps[@]+"${newly_installed_deps[@]}"}"; do
  case "$d" in
    xdg-desktop-portal|xdg-desktop-portal-*|systemd|bash|glibc|coreutils|pacman|sudo|linux|linux-*|filesystem|base|wayfire|wf-config|wayland|wlroots*) continue ;;
  esac
  if ! grep -qx "PKG=$d" "$manifest_file" 2>/dev/null && ! grep -qx "DEP=$d" "$manifest_file" 2>/dev/null; then
    printf 'DEP=%s\n' "$d" >>"$manifest_file"
  fi
done
for s in "${newly_enabled_svcs[@]+"${newly_enabled_svcs[@]}"}"; do
  grep -qx "SVC=$s" "$manifest_file" 2>/dev/null || printf 'SVC=%s\n' "$s" >>"$manifest_file"
done

# Build dedicated `abricos-wayfire` launcher CLI wrapper.
tmp_bin="$(mktemp)"
if [[ "$INSTALL_DIR" == "$CFG_HOME/quickshell/abricos-wayfire" ]]; then
  dir_line='DIR="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/abricos-wayfire"'
else
  printf -v dir_line 'DIR=%q' "$INSTALL_DIR"
fi
printf -v repo_line 'REPO=%q; [[ -n "${ABRICOS_REPO:-}" ]] && REPO="$ABRICOS_REPO"' "$repo_url"
printf -v branch_line 'BRANCH=%q; [[ -n "${ABRICOS_BRANCH:-}" ]] && BRANCH="$ABRICOS_BRANCH"' "$repo_branch"

{
  printf '#!/usr/bin/env bash\n'
  printf 'export ABRICOS_VARIANT="wayfire"\n'
  printf 'export ABRICOS_CONFIG="${ABRICOS_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/abricos/wayfire/config.json}"\n'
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
      echo "Usage: abricos-wayfire greeter [--disable | --detect-only | --yes]"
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
  ABRICOS_GREETER_ICONS="$DIR/assets/icons" ABRICOS_GREETER_WALLS="$DIR/assets/wallpapers" \
    exec qs -p "$DIR/greeter" "$@"
fi
if [[ "${1:-}" == "uninstall" ]]; then
  shift
  if [[ ! -f "$DIR/scripts/uninstall.sh" ]]; then
    echo "Error: $DIR/scripts/uninstall.sh not found." >&2
    exit 1
  fi
  tmp_u="$(mktemp "${TMPDIR:-/tmp}/abricos-uninstall.XXXXXX.sh")" || exit 1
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
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/abricos-update.XXXXXX")"
  trap 'rm -rf "$tmp"' EXIT INT TERM
  mkdir -p "$tmp/src"
  echo "Updating Abricos ($BRANCH)..."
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
    echo "Error: failed to download Abricos ($BRANCH) without login." >&2
    echo "Check your internet connection, or make sure $REPO is public on GitHub." >&2
    exit 1
  fi
  INSTALL_DIR="$DIR" BIN_DIR="$(cd "$(dirname "$0")" && pwd)" ABRICOS_REPO="$REPO" ABRICOS_BRANCH="$BRANCH" \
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

# Build the shared session-aware `abricos` dispatcher (matches abricos-mango verbatim).
tmp_disp="$(mktemp)"
cat >"$tmp_disp" <<'DISPATCHER_EOF'
#!/usr/bin/env bash
# Managed by abricos-shell dispatcher — routes `abricos` to the active compositor shell variant.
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
chosen=""
if [[ -n "${ABRICOS_VARIANT:-}" ]]; then
  case "${ABRICOS_VARIANT,,}" in
    mango|wayfire) chosen="$(find_cli "abricos-${ABRICOS_VARIANT,,}")" ;;
  esac
fi
if [[ -z "$chosen" ]]; then
  if [[ -n "${WAYFIRE_SOCKET:-}" || "$desktop_lower" == *wayfire* ]]; then
    chosen="$(find_cli abricos-wayfire)"
  elif [[ -n "${MANGO_INSTANCE_SIGNATURE:-}" || "$desktop_lower" == *mango* ]]; then
    chosen="$(find_cli abricos-mango)"
  fi
fi
if [[ -z "$chosen" ]] && command -v pgrep >/dev/null 2>&1; then
  my_uid="$(id -u)"
  if pgrep -u "$my_uid" -x wayfire >/dev/null 2>&1; then
    chosen="$(find_cli abricos-wayfire)"
  elif pgrep -u "$my_uid" -x mango >/dev/null 2>&1; then
    chosen="$(find_cli abricos-mango)"
  fi
fi
if [[ -z "$chosen" ]]; then
  wf_cli="$(find_cli abricos-wayfire)"
  mg_cli="$(find_cli abricos-mango)"
  if [[ -n "$mg_cli" && -z "$wf_cli" ]]; then
    chosen="$mg_cli"
  elif [[ -n "$wf_cli" && -z "$mg_cli" ]]; then
    chosen="$wf_cli"
  elif [[ -n "$mg_cli" ]]; then
    chosen="$mg_cli"
  elif [[ -n "$wf_cli" ]]; then
    chosen="$wf_cli"
  fi
fi
if [[ -z "$chosen" ]]; then
  echo "Error: no Abricos shell variant installed (expected abricos-mango or abricos-wayfire)." >&2
  exit 1
fi
exec "$chosen" "$@"
DISPATCHER_EOF

_last_installed_cli=""
install_cli_file() {
  local src_tmp="$1" cli_name="$2"
  local target="$BIN_DIR/$cli_name" fallback="$HOME/.local/bin/$cli_name"
  local out_path=""
  local sudo_install=(sudo)
  [[ ! -t 0 ]] && sudo_install=(sudo -n)
  files_equal() { command -v cmp >/dev/null 2>&1 && cmp -s "$1" "$2"; }
  if [[ -f "$target" ]] && files_equal "$src_tmp" "$target"; then
    out_path="$target"
    ok_msg "Launcher command already up to date: $out_path"
  elif [[ ! -e "$target" && -f "$fallback" ]] && files_equal "$src_tmp" "$fallback"; then
    out_path="$fallback"
    ok_msg "Launcher command already up to date: $out_path"
  elif [[ -w "$BIN_DIR" ]] || ([[ ! -e "$BIN_DIR" ]] && [[ -w "$(dirname "$BIN_DIR")" ]]); then
    install -Dm755 "$src_tmp" "$target"
    out_path="$target"
    ok_msg "Installed launcher command: $out_path"
  elif command -v sudo >/dev/null 2>&1 && { if [[ -t 0 ]]; then info "Installing $cli_name to $target (requires sudo)..."; fi; "${sudo_install[@]}" install -Dm755 "$src_tmp" "$target"; }; then
    out_path="$target"
    ok_msg "Installed launcher command: $out_path"
  else
    warn "Could not write to $target; installing to $fallback instead."
    install -Dm755 "$src_tmp" "$fallback"
    out_path="$fallback"
    ok_msg "Installed launcher command: $out_path"
    if [[ -f "$target" ]]; then
      warn "An older $target still exists and may shadow $fallback in PATH (update with sudo)."
    fi
  fi
  _last_installed_cli="$out_path"
}

install_cli_file "$tmp_bin" "$CLI_NAME"
installed_bin="$_last_installed_cli"
rm -f "$tmp_bin"
tmp_bin=""

install_cli_file "$tmp_disp" "abricos"
installed_disp="$_last_installed_cli"
rm -f "$tmp_disp"
tmp_disp=""

if [[ "$real_dst" != "$real_old" && -e "$old_root/shell.qml" ]]; then
  warn "$old_root/shell.qml exists; always launch Wayfire shell via '$CLI_NAME' (or move/remove $old_root/shell.qml)."
fi

# ── Step 4: Wayfire Config, Portals, Weather & Finish ───────────
section "4/4" "Wayfire Config & Finish"

# Ensure xdg-desktop-portal routes ScreenCast & Screenshot to xdg-desktop-portal-wlr on Wayfire
# (for Discord / browser / OBS screensharing). Left on the system on uninstall.
if [[ ! -f "/usr/share/xdg-desktop-portal/wayfire-portals.conf" && ! -f "$portal_user_conf" ]]; then
  mkdir -p "$CFG_HOME/xdg-desktop-portal"
  cat >"$portal_user_conf" <<'PORTAL_CONF'
[preferred]
default=gtk;wlr
org.freedesktop.impl.portal.ScreenCast=wlr
org.freedesktop.impl.portal.Screenshot=wlr
PORTAL_CONF
  ok_msg "Configured wlroots screensharing portal: $portal_user_conf"
fi

# Migrate any existing <install_dir>/config.json + custom themes/*.json into the isolated Wayfire config file.
cfg_file="$USER_CFG_FILE"
mkdir -p "$(dirname "$cfg_file")"
if [[ ! -f "$cfg_file" && -f "$INSTALL_DIR/scripts/config-share.sh" ]]; then
  if bash "$INSTALL_DIR/scripts/config-share.sh" init "$INSTALL_DIR" "$cfg_file"; then
    ok_msg "Migrated existing settings & custom themes into $cfg_file"
  fi
fi

# Default liveNetwork to true for fresh configs (or older schemaVersion < 6).
if command -v python3 >/dev/null 2>&1; then
  python3 - "$cfg_file" <<'PY'
import json, os, sys
path = sys.argv[1]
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
if not existed:
    data["schemaVersion"] = 1
    data["liveNetwork"] = True
    changed = True
elif data.get("liveNetwork") is not True and ver < 6:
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

# Sync ~/.config/wayfire/wayfire.ini via scripts/sync-wayfire-keybinds.sh using existing config.json
# keybinds (when present) merged over Wayfire defaults.
sync_wf_script="$INSTALL_DIR/scripts/sync-wayfire-keybinds.sh"
if [[ -f "$sync_wf_script" ]] && command -v python3 >/dev/null 2>&1; then
  kb_json="$(python3 - "$cfg_file" <<'PY'
import json, os, sys

cfg_path = sys.argv[1]
user_kb = {}
if os.path.isfile(cfg_path):
    try:
        with open(cfg_path, "r", encoding="utf-8") as f:
            loaded = json.load(f)
            if isinstance(loaded, dict) and isinstance(loaded.get("keybinds"), dict):
                user_kb = loaded["keybinds"]
    except Exception:
        user_kb = {}

mod_keys = {
    "Super_L": "SUPER", "Super_R": "SUPER",
    "Control_L": "CTRL", "Control_R": "CTRL",
    "Alt_L": "ALT", "Alt_R": "ALT",
    "Shift_L": "SHIFT", "Shift_R": "SHIFT",
}

actions = [
    ("start",         "SUPER+Super_L",  "abricos-wayfire ipc call bar toggleMenu start"),
    ("launcher",      "SUPER+d",        "abricos-wayfire ipc call bar toggleMenu launcher"),
    ("quickSettings", "SUPER+a",        "abricos-wayfire ipc call bar toggleMenu quickSettings"),
    ("audioControl",  "SUPER+CTRL+v",   "abricos-wayfire ipc call bar toggleAudio"),
    ("settings",      "SUPER+Escape",   "abricos-wayfire ipc call bar toggleMenu settings"),
    ("clipboard",     "SUPER+v",        "abricos-wayfire ipc call bar toggleMenu clipboard"),
    ("notifications", "SUPER+h",        "abricos-wayfire ipc call bar toggleMenu notifications"),
    ("power",         "SUPER+p",        "abricos-wayfire ipc call bar togglePower"),
    ("screenshot",    "SUPER+SHIFT+s",  "abricos-wayfire screenshot"),
]
for i in range(1, 10):
    actions.append((f"app{i}", f"SUPER+{i}", f"abricos-wayfire ipc call bar launchApp {i}"))
for i in range(1, 10):
    actions.append((f"appNew{i}", f"SUPER+SHIFT+{i}", f"abricos-wayfire ipc call bar launchAppNew {i}"))

entries = []
for aid, default_bind, cmd in actions:
    raw = user_kb[aid] if aid in user_kb and user_kb[aid] is not None else default_bind
    s = str(raw).strip()
    if not s:
        continue
    parts = [p.strip() for p in s.split("+") if p.strip()]
    if not parts:
        continue
    key = parts[-1]
    mod_parts = parts[:-1]
    mods = "+".join(mod_parts) if mod_parts else "NONE"
    is_mod_tap = (len(mod_parts) == 1 and mod_keys.get(key) == mod_parts[0]) or (len(mod_parts) == 0 and key in mod_keys)
    entries.append({
        "id": aid,
        "mode": "bindr" if is_mod_tap else "bind",
        "mods": mods,
        "key": key,
        "cmd": cmd,
    })

print(json.dumps(entries))
PY
)"
  if bash "$sync_wf_script" "$kb_json"; then
    ok_msg "Configured Wayfire plugins, autostart & keybinds: $wayfire_ini"
  else
    warn "Could not update $wayfire_ini automatically; check scripts/sync-wayfire-keybinds.sh."
  fi
elif ! command -v python3 >/dev/null 2>&1; then
  warn "python3 not found — skipping automatic $wayfire_ini update."
fi

# Sync matching window titlebar colors into ~/.config/wayfire/wayfire.ini ([pixdecor] + fallback [decoration]).
sync_wf_theme="$INSTALL_DIR/scripts/sync-wayfire-theme.sh"
if [[ -f "$sync_wf_theme" ]] && command -v python3 >/dev/null 2>&1; then
  wf_theme_args=()
  while IFS= read -r line; do
    wf_theme_args+=("$line")
  done < <(python3 - "$cfg_file" <<'PY'
import json, os, sys
cfg_path = sys.argv[1]
data = {}
if os.path.isfile(cfg_path):
    try:
        with open(cfg_path, "r", encoding="utf-8") as f:
            loaded = json.load(f)
            if isinstance(loaded, dict):
                data = loaded
    except Exception:
        data = {}
if data.get("syncWayfireTitlebars") is False:
    sys.exit(0)
fg = str(data.get("colorIslandBg") or "#1E2B52").strip()
bg = str(data.get("colorCardBg") or "#28396B").strip()
txt = str(data.get("colorText") or "#F2F5FF").strip()
acc = str(data.get("colorAccent") or "#A9C0FF").strip()
try:
    rad = max(0, min(20, int(round(float(data.get("islandRadius", 12))))))
except Exception:
    rad = 12
for a in ("--fg", fg, "--bg", bg, "--fg-text", txt, "--bg-text", txt, "--button", txt, "--accent", acc, "--radius", str(rad)):
    print(a)
PY
  )
  if (( ${#wf_theme_args[@]} > 0 )); then
    if bash "$sync_wf_theme" "${wf_theme_args[@]}"; then
      ok_msg "Synced Wayfire window titlebar theme colors: $wayfire_ini"
    else
      warn "Could not sync Wayfire titlebar colors automatically; check scripts/sync-wayfire-theme.sh."
    fi
  fi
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

# Abricos Login Manager (greetd): ask user whether to replace their default login manager.
greeter_script="$INSTALL_DIR/scripts/install-greeter.sh"
if [[ -f "$greeter_script" ]]; then
  g_flags=()
  (( YES )) && g_flags+=(--yes)
  if (( INSTALL_GREETER )); then
    echo
    info "Setting up Abricos Login Manager (greetd)..."
    bash "$greeter_script" --install "$INSTALL_DIR" "$CURRENT_USER" "${g_flags[@]+"${g_flags[@]}"}" \
      || warn "Greeter setup failed; retry later with '$CLI_NAME greeter'."
  elif (( UPDATE_MODE )) && [[ -d "${GREETER_ROOT:-}/usr/share/abricos-greeter" ]]; then
    if [[ -t 0 ]] && (( ! YES )); then
      echo
      if ask_yn "Abricos Login Manager is installed — update system greeter files now?" "y"; then
        bash "$greeter_script" --update-files "$INSTALL_DIR" "$CURRENT_USER" \
          || warn "Could not update greeter files; run '$CLI_NAME greeter' to retry."
      fi
    elif (( YES )) && { [[ -n "${GREETER_ROOT:-}" ]] || sudo -n true 2>/dev/null; }; then
      info "Updating Abricos Login Manager system files..."
      bash "$greeter_script" --update-files "$INSTALL_DIR" "$CURRENT_USER" \
        || warn "Could not update greeter files; run '$CLI_NAME greeter' to retry."
    else
      info "Abricos Login Manager is installed; run '$CLI_NAME greeter' to refresh system greeter files."
    fi
  elif (( ! YES && ! UPDATE_MODE )) && [[ -t 0 ]]; then
    echo
    info "Abricos Login Manager (greetd):"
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
    printf '     %sInstalls greetd + Abricos blurred-wallpaper login screen synced to your theme%s\n' "$C_DIM" "$C_RESET"
    printf '     %s(takes effect on next reboot; does not close your current session).%s\n' "$C_DIM" "$C_RESET"
    if ask_yn "Replace your default login manager with Abricos Login Manager (greetd)?" "n"; then
      bash "$greeter_script" --install "$INSTALL_DIR" "$CURRENT_USER" \
        || warn "Greeter setup failed; retry later with '$CLI_NAME greeter'."
    else
      info "Kept your existing login manager (you can switch anytime with '$CLI_NAME greeter')."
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

# Auto-start (or restart) ONLY inside a Wayfire Wayland session; NEVER touch sibling instances.
desktop_env="${XDG_CURRENT_DESKTOP:-}:${XDG_SESSION_DESKTOP:-}:${DESKTOP_SESSION:-}"
desktop_lower="${desktop_env,,}"
in_wayfire_session=0
if [[ "${XDG_SESSION_TYPE:-}" != "tty" ]] && {
  [[ -n "${WAYFIRE_SOCKET:-}" ]] \
  || [[ -n "${WAYLAND_DISPLAY:-}" && "$desktop_lower" == *wayfire* ]] \
  || { [[ -n "${WAYLAND_DISPLAY:-}" ]] && command -v pgrep >/dev/null 2>&1 && pgrep -u "$CURRENT_USER" -x wayfire >/dev/null 2>&1; };
}; then
  in_wayfire_session=1
fi

if (( in_wayfire_session )); then
  if command -v qs >/dev/null 2>&1; then
    killed=0
    qs kill -p "$INSTALL_DIR" >/dev/null 2>&1 && killed=1 || true
    if (( killed )); then
      my_uid="$(id -u)"
      for _ in 1 2 3 4 5 6 7 8 9 10; do
        still_up=0
        for pid_dir in /proc/[0-9]*; do
          [[ -r "$pid_dir/comm" && -r "$pid_dir/cmdline" ]] || continue
          [[ "$(stat -c %u "$pid_dir" 2>/dev/null || true)" == "$my_uid" ]] || continue
          read -r comm <"$pid_dir/comm" 2>/dev/null || continue
          [[ "$comm" == "qs" || "$comm" == "quickshell" ]] || continue
          cmd_str="$(tr '\0' ' ' <"$pid_dir/cmdline" 2>/dev/null || true)"
          if matches_install_dir "$cmd_str"; then
            still_up=1; break
          fi
        done
        (( ! still_up )) && break
        sleep 0.15
      done
      info "Restarting $CLI_NAME in the background..."
    else
      info "Starting $CLI_NAME in the background..."
    fi
    if (cd "$INSTALL_DIR" && ABRICOS_VARIANT="wayfire" ABRICOS_CONFIG="$USER_CFG_FILE" qs -p "$INSTALL_DIR" -d </dev/null >/dev/null 2>&1); then
      ok_msg "Abricos (Wayfire) is now running in the background."
    else
      warn "Could not start $CLI_NAME automatically; run '$CLI_NAME' to see logs."
    fi
  fi
else
  info "Not inside a Wayfire session — Abricos (Wayfire) will start automatically on your next Wayfire session."
fi

# ── Completion card ─────────────────────────────────────────────
rule="$(hr_line 64)"
echo
printf '%s%s%s%s%s\n' "$C_GREEN" "$BOX_TL" "$rule" "$BOX_TR" "$C_RESET"
box_line "$C_GREEN" "$C_GREEN$C_BOLD" "$SYM_OK  Abricos (Wayfire) installed successfully!" 64
printf '%s%s%s%s%s\n' "$C_GREEN" "$BOX_BL" "$rule" "$BOX_BR" "$C_RESET"
echo
printf '  %sCommands:%s\n' "$C_BOLD" "$C_RESET"
printf '    %s%-31s%s %s\n' "$C_CYAN" "abricos-wayfire"                 "$C_RESET" "start in foreground (Ctrl+C stops it)"
printf '    %s%-31s%s %s\n' "$C_CYAN" "abricos-wayfire -d"              "$C_RESET" "start in background (stop with: abricos-wayfire kill)"
printf '    %s%-31s%s %s\n' "$C_CYAN" "abricos-wayfire update"          "$C_RESET" "pull updates from wayfire branch & restart"
printf '    %s%-31s%s %s\n' "$C_CYAN" "abricos-wayfire log -f"          "$C_RESET" "follow live logs"
printf '    %s%-31s%s %s\n' "$C_CYAN" "abricos-wayfire screenshot"      "$C_RESET" "frozen region screenshot (region|copy|full|all|window|edit)"
printf '    %s%-31s%s %s\n' "$C_CYAN" "abricos-wayfire greeter"         "$C_RESET" "set up cross-shell greetd login manager (--disable to turn off)"
printf '    %s%-31s%s %s\n' "$C_CYAN" "abricos-wayfire greeter-preview" "$C_RESET" "preview the login screen safely (Esc to close)"
printf '    %s%-31s%s %s\n' "$C_CYAN" "abricos-wayfire uninstall"       "$C_RESET" "remove Abricos (Wayfire) & hooks (--keep-config)"
printf '    %s%-31s%s %s\n' "$C_CYAN" "abricos-wayfire export [file]"   "$C_RESET" "export shareable config.json (settings + custom themes)"
printf '    %s%-31s%s %s\n' "$C_CYAN" "abricos-wayfire import <file>"   "$C_RESET" "import a shared config.json & live-reload Abricos"
printf '    %s%-31s%s %s\n' "$C_CYAN" "abricos-wayfire help"            "$C_RESET" "show TUI command, IPC & keybind reference"
printf '    %s%-31s%s %s\n' "$C_CYAN" "abricos"                         "$C_RESET" "session-aware dispatcher (routes to active compositor variant)"
echo
printf '  %sWayfire keybinds%s %s(%s)%s:\n' "$C_BOLD" "$C_RESET" "$C_DIM" "$wayfire_ini" "$C_RESET"
printf '    Super (start menu) | Super+D (launcher) | Super+A (quick settings) | Super+Ctrl+V (audio)\n'
printf '    Super+V (clipboard) | Super+H (notifications) | Super+Escape (settings) | Super+P (power)\n'
printf '    Super+Shift+S (screenshot) | Super+1..9 (taskbar apps) | Super+Shift+1..9 (new window)\n'
echo
printf '  %sNotes:%s\n' "$C_BOLD" "$C_RESET"
printf '    %s Stop other bars or notification daemons (mako, dunst, waybar) first.\n' "$SYM_BULLET"
printf '    %s Settings & custom themes live in 1 isolated file: %s\n' "$SYM_BULLET" "$USER_CFG_FILE"
if [[ "$installed_bin" == "$HOME/.local/bin/$CLI_NAME" || "$installed_disp" == "$HOME/.local/bin/abricos" ]] \
   && [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
  warn "Add \$HOME/.local/bin to your PATH to run '$CLI_NAME' and 'abricos' from anywhere."
fi
if (( removed_src )); then
  info "Note: $SRC was removed; run 'cd' if your shell is still inside it."
fi
echo
