#!/usr/bin/env bash
# Completely removes Abricos Shell for Mango Stacking (`abricos-mango_stacking`), returning the
# system to its pre-install state: stops Abricos (Mango Stacking) & its swaybg, removes
# ~/.config/mango_conf hooks & empty dirs (never touching ~/.config/mango), removes the shared
# Abricos Login Manager (greetd) & shared `abricos` dispatcher ONLY when no sibling
# (`abricos-mango` / `abricos-wayfire`) installation remains, disables systemd services enabled by
# Abricos, optionally removes ONLY packages Abricos itself installed (excluding protected packages
# and any packages listed in a sibling manifest), cleans empty Quickshell cache/state/config
# directories, and removes the `abricos-mango_stacking` CLI.
#
# Usage:
#   abricos-mango_stacking uninstall [options]
#   bash scripts/uninstall.sh [options]
#
# Options:
#   --keep-config      save a backup copy of config.json before removing the shell folder
#   --keep-packages    skip removing packages that Abricos installed
#   -y, --yes          skip confirmation prompts (also removes Abricos-installed packages unless --keep-packages)
#   --no-color         disable ANSI colors
#   --dir <path>       override install directory (default: ~/.config/quickshell/abricos-mango_stacking)
#   --bin <path>       override launcher binary path
#   -h, --help         show this help

set -euo pipefail

ROOT="${UNINSTALL_ROOT:-}"
CLI_NAME="abricos-mango_stacking"
INSTALL_DIR="${INSTALL_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/abricos-mango_stacking}"
DIR_EXPLICIT=0
BIN_PATH=""
KEEP_CONFIG=0
KEEP_PACKAGES=0
YES=0
USE_COLOR=1
SELF_CLEANUP=0
SELF_PATH="$0"
_TMP_FILES=()

while (( $# > 0 )); do
  case "$1" in
    --dir)
      [[ $# -ge 2 ]] || { echo "Option --dir requires a path." >&2; exit 2; }
      INSTALL_DIR="$2"; DIR_EXPLICIT=1; shift 2 ;;
    --bin)
      [[ $# -ge 2 ]] || { echo "Option --bin requires a path." >&2; exit 2; }
      BIN_PATH="$2"; shift 2 ;;
    --keep-config)   KEEP_CONFIG=1; shift ;;
    --keep-packages) KEEP_PACKAGES=1; shift ;;
    -y|--yes)        YES=1; shift ;;
    --no-color)      USE_COLOR=0; shift ;;
    --self-cleanup)  SELF_CLEANUP=1; shift ;;
    -h|--help)       sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *)               printf 'Unknown option: %s\nRun with --help to see available options.\n' "$1" >&2; exit 2 ;;
  esac
done
[[ "$INSTALL_DIR" != "/" ]] && INSTALL_DIR="${INSTALL_DIR%/}"

if (( EUID == 0 )) && [[ -z "$ROOT" ]] && (( ! DIR_EXPLICIT )); then
  echo "Do not run abricos-mango_stacking uninstall as root (sudo); it will invoke sudo when needed." >&2
  exit 1
fi

cleanup_self() {
  (( ${#_TMP_FILES[@]} > 0 )) && rm -f "${_TMP_FILES[@]}" 2>/dev/null || true
  (( SELF_CLEANUP )) && [[ -f "$SELF_PATH" ]] && rm -f "$SELF_PATH" 2>/dev/null || true
}
trap cleanup_self EXIT

# ── Styling helpers (matching install.sh) ───────────────────────
C_RESET="" C_BOLD="" C_DIM="" C_RED="" C_GREEN="" C_YELLOW="" C_CYAN=""
if [[ -t 1 && -z "${NO_COLOR:-}" && "${TERM:-dumb}" != "dumb" ]] && (( USE_COLOR )); then
  C_RESET=$'\033[0m' C_BOLD=$'\033[1m' C_DIM=$'\033[2m'
  C_RED=$'\033[31m' C_GREEN=$'\033[32m' C_YELLOW=$'\033[33m' C_CYAN=$'\033[36m'
fi

BOX_TL="+" BOX_TR="+" BOX_BL="+" BOX_BR="+" BOX_H="-" BOX_V="|"
SYM_OK="[ok]" SYM_WARN="[!]" SYM_ARROW=">" SYM_BULLET="-"
if [[ "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" =~ [Uu][Tt][Ff]-?8 ]]; then
  BOX_TL="╭" BOX_TR="╮" BOX_BL="╰" BOX_BR="╯" BOX_H="─" BOX_V="│"
  SYM_OK="✓" SYM_WARN="!" SYM_ARROW="›" SYM_BULLET="•"
fi

hr_line() {
  local n="$1" out="" i
  for (( i = 0; i < n; i++ )); do out+="$BOX_H"; done
  printf '%s' "$out"
}

box_line() {
  local bc="$1" tc="$2" text="$3" width="${4:-64}"
  local pad=$(( width - 1 - ${#text} ))
  (( pad < 0 )) && pad=0
  printf '%s%s%s %s%s%s%*s%s%s%s\n' \
    "$bc" "$BOX_V" "$C_RESET" "$tc" "$text" "$C_RESET" "$pad" "" "$bc" "$BOX_V" "$C_RESET"
}

info()    { printf '  %s%s%s %s\n' "$C_CYAN" "$SYM_ARROW" "$C_RESET" "$*"; }
ok_msg()  { printf '  %s%s%s %s\n' "$C_GREEN" "$SYM_OK" "$C_RESET" "$*"; }
warn()    { printf '  %s%s%s %s\n' "$C_YELLOW" "$SYM_WARN" "$C_RESET" "$*" >&2; }

ask_yn() {
  local prompt="$1" default="${2:-n}" reply="" hint="[y/N]"
  [[ "$default" == "y" ]] && hint="[Y/n]"
  if (( YES )); then
    [[ "$default" == "y" ]] && return 0 || return 1
  fi
  if [[ ! -t 0 ]]; then
    [[ "$default" == "y" ]] && return 0 || return 1
  fi
  while true; do
    printf '  %s%s%s %s %s%s%s ' "$C_BOLD" "$SYM_ARROW" "$C_RESET" "$prompt" "$C_DIM" "$hint" "$C_RESET"
    if ! IFS= read -r reply; then
      echo
      [[ "$default" == "y" ]] && return 0 || return 1
    fi
    reply="${reply,,}"
    reply="${reply#"${reply%%[![:space:]]*}"}"
    reply="${reply%"${reply##*[![:space:]]}"}"
    [[ -z "$reply" ]] && reply="$default"
    case "$reply" in
      y|yes) return 0 ;;
      n|no)  return 1 ;;
      *)     printf '    %sPlease answer y or n.%s\n' "$C_DIM" "$C_RESET" ;;
    esac
  done
}

run_root() {
  if [[ -n "$ROOT" ]] || (( EUID == 0 )); then
    "$@"
  else
    sudo "$@"
  fi
}

is_abricos_dispatcher() {
  local f="$1"
  [[ -f "$f" && -r "$f" ]] || return 1
  grep -q 'Managed by abricos-shell dispatcher' "$f" 2>/dev/null
}

is_abricos_wrapper() {
  local f="$1"
  [[ -f "$f" && -r "$f" ]] || return 1
  grep -Eq 'ABRICOS_VARIANT="(wayfire|mango)"' "$f" 2>/dev/null && return 1
  grep -Eq 'ABRICOS_VARIANT="mango_stacking"|exec qs -p "\$DIR"|abricos-update\.|abricos-uninstall\.' "$f" 2>/dev/null
}

is_safe_shell_dir() {
  local d="$1"
  [[ -d "$d" ]] || return 1
  local real_d real_home real_cfg real_qs
  real_d="$(readlink -f "$d" 2>/dev/null || printf '%s' "$d")"
  real_home="$(readlink -f "$HOME" 2>/dev/null || printf '%s' "$HOME")"
  real_cfg="$(readlink -f "${XDG_CONFIG_HOME:-$HOME/.config}" 2>/dev/null || printf '%s' "${XDG_CONFIG_HOME:-$HOME/.config}")"
  real_qs="$(readlink -f "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell" 2>/dev/null || printf '%s' "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell")"
  case "$real_d" in
    ""|"/"|"$real_home"|"$real_cfg"|"$real_qs") return 1 ;;
  esac
  [[ -f "$real_d/.abricos-shell" || -f "$real_d/.abricos-shell-managed" ]] && return 0
  [[ -f "$real_d/shell.qml" && -f "$real_d/services/ConfigDefaults.js" ]] && return 0
  return 1
}

# Packages that must NEVER be auto-uninstalled even if somehow listed in a manifest
# (including xdg-desktop-portal & xdg-desktop-portal-wlr for Discord/Wayland screensharing).
is_protected_pkg() {
  case "$1" in
    systemd|bash|glibc|coreutils|pacman|sudo|linux|linux-*|filesystem|base|mango|mango_stacking|mangowm|wayfire|wayland|wlroots*|xdg-desktop-portal|xdg-desktop-portal-*) return 0 ;;
    *) return 1 ;;
  esac
}

# ── Discover installed Abricos components & install manifests ────
cfg_root="${XDG_CONFIG_HOME:-$HOME/.config}"
cache_root="${XDG_CACHE_HOME:-$HOME/.cache}"
state_root="${XDG_STATE_HOME:-$HOME/.local/state}"
data_root="${XDG_DATA_HOME:-$HOME/.local/share}"

mango_dir="$cfg_root/mango_conf"
mango_cfg_dir="$mango_dir/cfg"
mango_main="$mango_dir/config.conf"
mango_abricos="$mango_cfg_dir/abricos-quickshell.conf"
mango_theme="$mango_cfg_dir/abricos-theme.conf"
mango_cursor="$mango_cfg_dir/abricos-cursor.conf"
user_cfg_dir="$cfg_root/abricos/mango_stacking"
user_cfg_file="${ABRICOS_CONFIG:-$user_cfg_dir/config.json}"
user_greeter_state="$state_root/abricos-greeter"

greeter_share="${ROOT}/usr/share/abricos-greeter"
greeter_etc="${ROOT}/etc/abricos-greeter"
greeter_var="${ROOT}/var/lib/abricos-greeter"
greeter_dropin="${ROOT}/etc/systemd/system/greetd.service.d/10-abricos-plymouth.conf"
greetd_toml="${ROOT}/etc/greetd/config.toml"

# Detect sibling installations (`abricos-mango` / `abricos-wayfire`) so shared dispatcher,
# greeter & packages are kept.
real_install="$(readlink -f "$INSTALL_DIR" 2>/dev/null || printf '%s' "$INSTALL_DIR")"
sibling_installed=0
declare -a sibling_dirs=()
for sib_name in abricos-mango abricos-wayfire; do
  sib_dir="$INSTALL_DIR/../$sib_name"
  real_sib="$(readlink -f "$sib_dir" 2>/dev/null || printf '%s' "$sib_dir")"
  if [[ "$real_sib" != "$real_install" ]] && is_safe_shell_dir "$sib_dir"; then
    sibling_installed=1
    sibling_dirs+=("$sib_dir")
  fi
  sib_bins=("${ROOT}/usr/local/bin/$sib_name" "$HOME/.local/bin/$sib_name")
  [[ -n "$BIN_PATH" ]] && sib_bins+=("$(dirname "$BIN_PATH")/$sib_name")
  for sb in "${sib_bins[@]}"; do
    if [[ -f "$sb" || -x "$sb" ]]; then
      sibling_installed=1
      break
    fi
  done
done

has_shell=0
is_safe_shell_dir "$INSTALL_DIR" && has_shell=1
has_user_cfg=0
[[ -f "$user_cfg_file" ]] && has_user_cfg=1

declare -a bin_targets=()
declare -A seen_bin=()
cli_candidates=("$BIN_PATH" "${ROOT}/usr/local/bin/$CLI_NAME" "$HOME/.local/bin/$CLI_NAME")
for candidate in "${cli_candidates[@]}"; do
  [[ -n "$candidate" && -f "$candidate" ]] || continue
  [[ "$(basename "$candidate")" == "abricos-wayfire" || "$(basename "$candidate")" == "abricos-mango" ]] && continue
  real_b="$(readlink -f "$candidate" 2>/dev/null || printf '%s' "$candidate")"
  [[ -n "${seen_bin[$real_b]+x}" ]] && continue
  if ! is_abricos_dispatcher "$candidate" && is_abricos_wrapper "$candidate"; then
    seen_bin["$real_b"]=1
    bin_targets+=("$candidate")
  fi
done
# Remove the shared `abricos` dispatcher ONLY when no sibling variant remains.
if (( ! sibling_installed )); then
  disp_candidates=("${ROOT}/usr/local/bin/abricos" "$HOME/.local/bin/abricos")
  [[ -n "$BIN_PATH" ]] && disp_candidates+=("$(dirname "$BIN_PATH")/abricos")
  for candidate in "${disp_candidates[@]}"; do
    [[ -n "$candidate" && -f "$candidate" ]] || continue
    real_b="$(readlink -f "$candidate" 2>/dev/null || printf '%s' "$candidate")"
    [[ -n "${seen_bin[$real_b]+x}" ]] && continue
    if is_abricos_dispatcher "$candidate" || is_abricos_wrapper "$candidate"; then
      seen_bin["$real_b"]=1
      bin_targets+=("$candidate")
    fi
  done
fi

has_mango=0
[[ -f "$mango_abricos" || -f "$mango_theme" || -f "$mango_cursor" ]] && has_mango=1
if [[ -f "$mango_main" ]] && grep -Eq 'abricos-(quickshell|theme|cursor)\.conf' "$mango_main" 2>/dev/null; then
  has_mango=1
fi

greeter_present=0
[[ -d "$greeter_share" || -d "$greeter_etc" || -d "$greeter_var" || -f "$greeter_dropin" ]] && greeter_present=1
if [[ -f "$greetd_toml" ]] && grep -q "Managed by abricos-shell" "$greetd_toml" 2>/dev/null; then
  greeter_present=1
fi
has_greeter=0
if (( greeter_present && ! sibling_installed )); then
  has_greeter=1
fi

has_user_state=0
if (( ! sibling_installed )) && [[ -d "$user_greeter_state" ]]; then
  has_user_state=1
fi

# Read sibling manifests so packages/services shared with sibling variants are excluded from removal.
declare -A sibling_pkgs=()
declare -A sibling_svcs=()
for sib_dir in "${sibling_dirs[@]+"${sibling_dirs[@]}"}"; do
  if [[ -f "$sib_dir/.abricos-manifest" && -r "$sib_dir/.abricos-manifest" ]]; then
    while IFS='=' read -r k v; do
      [[ -z "$k" || "$k" == \#* || -z "$v" ]] && continue
      case "$k" in
        PKG|DEP) sibling_pkgs["$v"]=1 ;;
        SVC)     sibling_svcs["$v"]=1 ;;
      esac
    done <"$sib_dir/.abricos-manifest"
  fi
done

# Parse manifests written by install.sh (& install-greeter.sh only when no sibling remains).
declare -a manifest_pkgs=()
declare -a manifest_deps=()
declare -a all_remove_pkgs=()
declare -a manifest_svcs=()
declare -A seen_pkg=()
declare -A seen_svc=()
prev_dms_recorded=0
prev_dms_val=""

manifest_files=("$INSTALL_DIR/.abricos-manifest")
(( ! sibling_installed )) && manifest_files+=("$greeter_var/install-manifest")

for mf in "${manifest_files[@]}"; do
  [[ -f "$mf" && -r "$mf" ]] || continue
  while IFS='=' read -r k v; do
    [[ -z "$k" || "$k" == \#* ]] && continue
    case "$k" in
      PKG|DEP)
        [[ -z "$v" ]] && continue
        is_protected_pkg "$v" && continue
        [[ -n "${sibling_pkgs[$v]+x}" ]] && continue
        if [[ -z "${seen_pkg[$v]+x}" ]]; then
          if [[ -n "$ROOT" ]] || ! command -v pacman >/dev/null 2>&1 || pacman -Qq "$v" >/dev/null 2>&1; then
            seen_pkg["$v"]=1
            if [[ "$k" == "PKG" ]]; then
              manifest_pkgs+=("$v")
            else
              manifest_deps+=("$v")
            fi
          fi
        fi
        ;;
      SVC)
        [[ -z "$v" ]] && continue
        [[ -n "${sibling_svcs[$v]+x}" ]] && continue
        if [[ -z "${seen_svc[$v]+x}" ]]; then
          seen_svc["$v"]=1
          manifest_svcs+=("$v")
        fi
        ;;
      PREV_DMS)
        prev_dms_recorded=1
        prev_dms_val="$v"
        ;;
    esac
  done <"$mf"
done
# Explicit packages first, then transitive dependencies installed alongside them.
all_remove_pkgs=("${manifest_pkgs[@]+"${manifest_pkgs[@]}"}" "${manifest_deps[@]+"${manifest_deps[@]}"}")

# ── Banner & Plan ───────────────────────────────────────────────
rule="$(hr_line 64)"
echo
printf '%s%s%s%s%s\n' "$C_RED" "$BOX_TL" "$rule" "$BOX_TR" "$C_RESET"
box_line "$C_RED" "$C_BOLD" "Abricos (Mango Stacking) — Uninstall" 64
printf '%s%s%s%s%s\n' "$C_RED" "$BOX_BL" "$rule" "$BOX_BR" "$C_RESET"
echo

if (( ! has_shell && ! has_user_cfg && ${#bin_targets[@]} == 0 && ! has_mango && ! has_greeter && ! has_user_state && ${#all_remove_pkgs[@]} == 0 && ${#manifest_svcs[@]} == 0 )); then
  info "Nothing to remove — Abricos (Mango Stacking) does not appear to be installed."
  exit 0
fi

printf '  %sThe following Abricos (Mango Stacking) items will be removed:%s\n' "$C_BOLD" "$C_RESET"
(( has_shell )) && printf '    %s Shell directory:       %s (+ empty parent & Quickshell caches)\n' "$SYM_BULLET" "$INSTALL_DIR"
(( has_user_cfg && ! KEEP_CONFIG )) && printf '    %s User settings file:    %s\n' "$SYM_BULLET" "$user_cfg_file"
(( KEEP_CONFIG )) && [[ -f "$user_cfg_file" || -f "$INSTALL_DIR/config.json" ]] && \
  printf '    %s Config kept/backed up: %s\n' "$SYM_BULLET" "$user_cfg_file"
for b in "${bin_targets[@]+"${bin_targets[@]}"}"; do
  printf '    %s Launcher command:      %s\n' "$SYM_BULLET" "$b"
done
(( has_mango )) && printf '    %s Mango Stacking hooks:  %s/abricos-*.conf & source line in config.conf\n' "$SYM_BULLET" "$mango_cfg_dir"
(( has_user_state )) && printf '    %s Session logs:          %s\n' "$SYM_BULLET" "$user_greeter_state"
(( has_greeter )) && printf '    %s Login manager (greetd): %s, %s, %s, drop-in & greetd.service disabled\n' \
  "$SYM_BULLET" "$greeter_share" "$greeter_etc" "$greeter_var"
if (( ${#manifest_svcs[@]} > 0 )); then
  printf '    %s Services enabled by Abricos: %s\n' "$SYM_BULLET" "${manifest_svcs[*]}"
fi
if (( ! KEEP_PACKAGES && ${#all_remove_pkgs[@]} > 0 )); then
  if (( ${#manifest_deps[@]} > 0 )); then
    printf '    %s Packages installed by Abricos (%d + %d dependencies): %s\n' \
      "$SYM_BULLET" "${#manifest_pkgs[@]}" "${#manifest_deps[@]}" "${all_remove_pkgs[*]}"
  else
    printf '    %s Packages & dependencies installed by Abricos: %s\n' "$SYM_BULLET" "${all_remove_pkgs[*]}"
  fi
fi
if (( sibling_installed )); then
  echo
  info "Detected sibling Abricos installation — keeping shared 'abricos' dispatcher, shared greeter, and sibling packages."
fi
echo
printf '  %sPreinstalled programs, xdg-desktop-portal(-wlr), and your mango_stacking settings are NEVER removed.%s\n\n' "$C_DIM" "$C_RESET"

if (( ! YES )); then
  if ! ask_yn "Proceed with removing Abricos?" "n"; then
    info "Uninstall cancelled — nothing was changed."
    exit 0
  fi
  echo
fi

# ── 1. Stop running Abricos instance & Abricos-spawned swaybg ─────
if [[ -z "$ROOT" ]]; then
  my_uid="$(id -u)"
  if command -v qs >/dev/null 2>&1; then
    qs kill -p "$INSTALL_DIR" >/dev/null 2>&1 || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do
      still_up=0
      for pid_dir in /proc/[0-9]*; do
        [[ -r "$pid_dir/comm" && -r "$pid_dir/cmdline" ]] || continue
        [[ "$(stat -c %u "$pid_dir" 2>/dev/null || true)" == "$my_uid" ]] || continue
        read -r comm <"$pid_dir/comm" 2>/dev/null || continue
        [[ "$comm" == "qs" || "$comm" == "quickshell" ]] || continue
        while IFS= read -r -d '' arg; do
          if [[ "$arg" == "$INSTALL_DIR" || "$arg" == "$INSTALL_DIR/"* \
             || "$arg" == "$real_install" || "$arg" == "$real_install/"* ]]; then
            still_up=1; break
          fi
        done <"$pid_dir/cmdline"
        (( still_up )) && break
      done
      (( ! still_up )) && break
      sleep 0.15
    done
  fi
  # Stop any swaybg owned by us whose command line points into Abricos's install folder.
  if [[ -n "$INSTALL_DIR" ]]; then
    for pid_dir in /proc/[0-9]*; do
      [[ -r "$pid_dir/comm" && -r "$pid_dir/cmdline" ]] || continue
      [[ "$(stat -c %u "$pid_dir" 2>/dev/null || true)" == "$my_uid" ]] || continue
      read -r comm <"$pid_dir/comm" 2>/dev/null || continue
      [[ "$comm" == "swaybg" ]] || continue
      cmd_str="$(tr '\0' ' ' <"$pid_dir/cmdline" 2>/dev/null || true)"
      if [[ "$cmd_str" == *"$INSTALL_DIR/"* || "$cmd_str" == *"$real_install/"* ]]; then
        kill "${pid_dir#/proc/}" 2>/dev/null || true
      fi
    done
  fi
  ok_msg "Stopped running Abricos (Mango Stacking) processes (if any)"
fi

# ── 2. Clean mango_stacking config hooks & empty cfg dir ─────────
if (( has_mango )); then
  rm -f "$mango_abricos" "$mango_theme" "$mango_cursor"
  if [[ -f "$mango_main" ]] && grep -Eq 'abricos-(quickshell|theme|cursor)\.conf' "$mango_main" 2>/dev/null; then
    target_mango="$mango_main"
    [[ -L "$mango_main" ]] && target_mango="$(readlink -f "$mango_main" 2>/dev/null || printf '%s' "$mango_main")"
    tmp_m="$(mktemp "$(dirname "$target_mango")/.config.XXXXXX")"
    _TMP_FILES+=("$tmp_m")
    grep -Ev '^[[:space:]]*source(_optional)?[[:space:]]*=.*abricos-(quickshell|theme|cursor)\.conf([[:space:]]|$)' "$target_mango" >"$tmp_m" || true
    chmod --reference="$target_mango" "$tmp_m" 2>/dev/null || true
    mv -f "$tmp_m" "$target_mango"
  fi
  rmdir "$mango_cfg_dir" 2>/dev/null || true
  ok_msg "Removed mango_stacking abricos config hooks"
  if [[ -z "$ROOT" ]] && command -v mmsg >/dev/null 2>&1 && [[ -n "${MANGO_INSTANCE_SIGNATURE:-}" ]]; then
    mmsg dispatch reload_config >/dev/null 2>&1 || true
  fi
fi

# Clean up Abricos-managed cursor environment & fallback index files if present.
cursor_envd="$cfg_root/environment.d/90-abricos-cursor.conf"
if [[ -f "$cursor_envd" ]] && grep -q '# Managed by Abricos' "$cursor_envd" 2>/dev/null; then
  rm -f "$cursor_envd"
  rmdir "$cfg_root/environment.d" 2>/dev/null || true
fi
for cidx in "$HOME/.icons/default/index.theme" "$data_root/icons/default/index.theme"; do
  if [[ -f "$cidx" ]] && grep -q '# Managed by Abricos' "$cidx" 2>/dev/null; then
    rm -f "$cidx"
    rmdir "$(dirname "$cidx")" 2>/dev/null || true
  fi
done

# ── 3. Remove Abricos Login Manager (greetd) if installed ────────
if (( has_greeter )); then
  info "Removing Abricos Login Manager (greetd)..."
  if [[ -z "$ROOT" && -d /run/systemd/system ]] && command -v systemctl >/dev/null 2>&1; then
    if systemctl is-enabled --quiet greetd.service 2>/dev/null; then
      run_root systemctl disable greetd.service || warn "Could not disable greetd.service automatically."
    fi
  fi
  if [[ -L "${ROOT}/etc/systemd/system/display-manager.service" ]]; then
    dm_tgt="$(readlink "${ROOT}/etc/systemd/system/display-manager.service" 2>/dev/null || true)"
    [[ "$(basename "$dm_tgt")" == "greetd.service" ]] && run_root rm -f "${ROOT}/etc/systemd/system/display-manager.service"
  fi
  if [[ -n "$ROOT" ]]; then
    rm -f "${ROOT}/etc/systemd/system/multi-user.target.wants/greetd.service" \
          "${ROOT}/etc/systemd/system/graphical.target.wants/greetd.service"
  fi

  run_root rm -rf "$greeter_share" "$greeter_etc" "$greeter_var"
  if [[ -f "$greeter_dropin" ]]; then
    run_root rm -f "$greeter_dropin"
    run_root rmdir "$(dirname "$greeter_dropin")" 2>/dev/null || true
  fi

  if [[ -f "$greetd_toml" ]] && grep -q "Managed by abricos-shell" "$greetd_toml" 2>/dev/null; then
    latest_bak=""
    for bak in "${ROOT}/etc/greetd"/config.toml.bak-*; do
      [[ -f "$bak" ]] && latest_bak="$bak"
    done
    if [[ -n "$latest_bak" ]]; then
      run_root mv -f "$latest_bak" "$greetd_toml"
      ok_msg "Restored previous greetd config from $(basename "$latest_bak")"
    else
      run_root rm -f "$greetd_toml"
      run_root rmdir "$(dirname "$greetd_toml")" 2>/dev/null || true
    fi
  fi

  if [[ -z "$ROOT" && -d /run/systemd/system ]] && command -v systemctl >/dev/null 2>&1; then
    run_root systemctl daemon-reload || true
  fi
  ok_msg "Removed Abricos Login Manager files and disabled greetd.service"

  # Restore previous login manager ONLY if one was previously enabled (never add one on barebone TTY setups).
  if [[ -z "$ROOT" && -d /run/systemd/system ]] && command -v systemctl >/dev/null 2>&1; then
    if (( prev_dms_recorded )); then
      if [[ -n "$prev_dms_val" ]]; then
        IFS=',' read -r -a prev_arr <<<"$prev_dms_val"
        first_dm="${prev_arr[0]}"
        if (( ! YES )) && [[ -t 0 ]]; then
          if ask_yn "Re-enable your previous login manager ($first_dm)?" "y"; then
            run_root systemctl enable --force "$first_dm" && ok_msg "Re-enabled $first_dm" || warn "Could not enable $first_dm"
          fi
        else
          run_root systemctl enable --force "$first_dm" && ok_msg "Re-enabled previous login manager: $first_dm" || true
        fi
      else
        ok_msg "No login manager was enabled before Abricos — restored bare TTY boot."
      fi
    else
      alt_dms=()
      for dm in sddm.service gdm.service lightdm.service ly.service ly@tty1.service ly@tty2.service lxdm.service slim.service emptty.service plasma-login-manager.service; do
        [[ -f "/usr/lib/systemd/system/$dm" || -f "/etc/systemd/system/$dm" ]] && alt_dms+=("$dm")
      done
      if (( ${#alt_dms[@]} > 0 )); then
        first_dm="${alt_dms[0]}"
        if (( ! YES )) && [[ -t 0 ]] && ask_yn "Detected $first_dm — re-enable it for next reboot?" "y"; then
          run_root systemctl enable --force "$first_dm" && ok_msg "Re-enabled $first_dm" || warn "Could not enable $first_dm"
        fi
      else
        info "No other display manager detected — next reboot will land on a bare TTY login prompt."
      fi
    fi
  fi
fi

# ── 4. Disable services that Abricos itself enabled ──────────────
if (( ${#manifest_svcs[@]} > 0 )) && [[ -z "$ROOT" && -d /run/systemd/system ]] && command -v systemctl >/dev/null 2>&1; then
  for svc in "${manifest_svcs[@]}"; do
    if systemctl is-enabled --quiet "$svc" 2>/dev/null; then
      if (( YES )) || ask_yn "Disable $svc (enabled during Abricos install)?" "y"; then
        run_root systemctl disable --now "$svc" 2>/dev/null || run_root systemctl disable "$svc" 2>/dev/null || true
        ok_msg "Disabled $svc"
      fi
    fi
  done
fi

# ── 5. Remove per-user state, shell dir & empty Quickshell dirs ─
if (( has_user_state )); then
  rm -rf "$user_greeter_state"
  ok_msg "Removed $user_greeter_state"
fi

if (( has_shell )); then
  if (( KEEP_CONFIG )) && [[ ! -f "$user_cfg_file" && -f "$INSTALL_DIR/config.json" ]]; then
    mkdir -p "$(dirname "$user_cfg_file")"
    cp "$INSTALL_DIR/config.json" "$user_cfg_file"
    ok_msg "Saved config backup to $user_cfg_file"
  fi
  rm -rf "$INSTALL_DIR"
  ok_msg "Removed $INSTALL_DIR"
fi

if (( has_user_cfg )); then
  if (( KEEP_CONFIG )); then
    ok_msg "Kept single-file user settings: $user_cfg_file"
  else
    rm -f "$user_cfg_file" "${user_cfg_file}.bak"
    rmdir "$user_cfg_dir" 2>/dev/null || true
    rmdir "$cfg_root/abricos" 2>/dev/null || true
    ok_msg "Removed user settings file: $user_cfg_file"
  fi
fi

# Remove ~/.config/quickshell ONLY if now empty; clear Quickshell caches only if no other Quickshell instance is running.
qs_cfg_dir="$cfg_root/quickshell"
rmdir "$qs_cfg_dir" 2>/dev/null || true
other_qs_running=0
if [[ -z "$ROOT" ]] && command -v pgrep >/dev/null 2>&1; then
  if pgrep -u "$(id -u)" -x 'qs|quickshell' >/dev/null 2>&1; then
    other_qs_running=1
  fi
fi
if [[ ! -d "$qs_cfg_dir" ]] && (( ! other_qs_running )); then
  removed_qs_cache=0
  for qd in "$cache_root/quickshell" "$state_root/quickshell" "$data_root/quickshell"; do
    if [[ -d "$qd" ]]; then
      rm -rf "$qd"
      removed_qs_cache=1
    fi
  done
  if [[ -z "$ROOT" && -d "/run/user/$(id -u)/quickshell" ]]; then
    rm -rf "/run/user/$(id -u)/quickshell" 2>/dev/null || true
    removed_qs_cache=1
  fi
  (( removed_qs_cache )) && ok_msg "Cleaned empty Quickshell cache/state/runtime directories"
fi

# ── 6. Remove `abricos` CLI launcher(s) ──────────────────────────
for b in "${bin_targets[@]+"${bin_targets[@]}"}"; do
  if [[ -w "$(dirname "$b")" ]]; then
    rm -f "$b"
  else
    run_root rm -f "$b"
  fi
  ok_msg "Removed launcher command: $b"
done

# ── 7. Remove all packages & dependencies that Abricos installed ─
if (( ! KEEP_PACKAGES && ${#all_remove_pkgs[@]} > 0 )); then
  if [[ -n "$ROOT" ]]; then
    # Sandbox verification marker
    printf '%s\n' "${all_remove_pkgs[@]}" >"${ROOT}/removed-packages.log"
    ok_msg "Removed Abricos packages & dependencies (sandbox): ${all_remove_pkgs[*]}"
  elif command -v pacman >/dev/null 2>&1; then
    echo
    info "Packages & dependencies installed alongside Abricos (preinstalled programs & portals excluded):"
    printf '    %s\n' "${all_remove_pkgs[*]}"
    if (( YES )) || { [[ -t 0 ]] && ask_yn "Remove all Abricos packages & dependencies via 'pacman -Rns'?" "y"; }; then
      live_pkgs=()
      for pkg in "${all_remove_pkgs[@]}"; do
        pacman -Qq "$pkg" >/dev/null 2>&1 && live_pkgs+=("$pkg")
      done
      removed_pkgs=()
      kept_pkgs=()
      if (( ${#live_pkgs[@]} > 0 )); then
        # Try removing the full set in one transaction first so mutual dependencies resolve cleanly.
        if run_root pacman -Rns --noconfirm "${live_pkgs[@]}" >/dev/null 2>&1; then
          removed_pkgs=("${live_pkgs[@]}")
        else
          # Multi-pass fallback: remove every package not required by unrelated user software/portals.
          remaining=("${live_pkgs[@]}")
          while (( ${#remaining[@]} > 0 )); do
            progress=0
            next_rem=()
            for pkg in "${remaining[@]}"; do
              if ! pacman -Qq "$pkg" >/dev/null 2>&1; then
                progress=1
                continue
              fi
              if run_root pacman -Rns --noconfirm "$pkg" >/dev/null 2>&1; then
                progress=1
              else
                next_rem+=("$pkg")
              fi
            done
            remaining=("${next_rem[@]+"${next_rem[@]}"}")
            (( ! progress )) && break
          done
          for pkg in "${live_pkgs[@]}"; do
            if pacman -Qq "$pkg" >/dev/null 2>&1; then
              kept_pkgs+=("$pkg")
            else
              removed_pkgs+=("$pkg")
            fi
          done
        fi
      fi
      (( ${#removed_pkgs[@]} > 0 )) && ok_msg "Removed Abricos packages & dependencies: ${removed_pkgs[*]}"
      (( ${#kept_pkgs[@]} > 0 )) && warn "Kept packages still required by other software: ${kept_pkgs[*]}"
    else
      info "Kept packages (--keep-packages)."
    fi
  fi
elif (( ! KEEP_PACKAGES && ${#all_remove_pkgs[@]} == 0 )); then
  info "No extra Abricos-installed packages recorded to remove (preinstalled programs untouched)."
fi

echo
printf '%s%s%s%s%s\n' "$C_GREEN" "$BOX_TL" "$rule" "$BOX_TR" "$C_RESET"
if (( sibling_installed )); then
  box_line "$C_GREEN" "$C_GREEN$C_BOLD" "$SYM_OK  Abricos (Mango Stacking) uninstalled (shared kept)." 64
else
  box_line "$C_GREEN" "$C_GREEN$C_BOLD" "$SYM_OK  Abricos (Mango Stacking) completely uninstalled." 64
fi
printf '%s%s%s%s%s\n' "$C_GREEN" "$BOX_BL" "$rule" "$BOX_BR" "$C_RESET"
echo
