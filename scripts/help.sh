#!/usr/bin/env bash
# Informative TUI reference for Abricos Shell for Mango Stacking (`abricos-mango_stacking help`).
# Usage: abricos-mango_stacking help [--no-color] [--dir <path>]

set -euo pipefail

INSTALL_DIR="${INSTALL_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/abricos-mango_stacking}"
USE_COLOR=1

while (( $# > 0 )); do
  case "$1" in
    --dir)
      [[ $# -ge 2 ]] || { echo "Option --dir requires a path" >&2; exit 2; }
      INSTALL_DIR="$2"; shift 2 ;;
    --no-color) USE_COLOR=0; shift ;;
    -h|--help)  shift ;;
    *)          shift ;;
  esac
done
[[ "$INSTALL_DIR" != "/" ]] && INSTALL_DIR="${INSTALL_DIR%/}"

# ── Styling (matches install.sh) ────────────────────────────────
C_RESET="" C_BOLD="" C_DIM="" C_GREEN="" C_YELLOW="" C_CYAN=""
if (( USE_COLOR )) && [[ -t 1 && -z "${NO_COLOR:-}" && "${TERM:-dumb}" != "dumb" ]]; then
  C_RESET=$'\033[0m' C_BOLD=$'\033[1m' C_DIM=$'\033[2m'
  C_GREEN=$'\033[32m' C_YELLOW=$'\033[33m' C_CYAN=$'\033[36m'
fi

BOX_TL="+" BOX_TR="+" BOX_BL="+" BOX_BR="+" BOX_H="-" BOX_V="|"
SYM_OK="[ok]" SYM_OFF="[--]" SYM_BULLET="*"
if [[ "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" =~ [Uu][Tt][Ff]-?8 ]]; then
  BOX_TL="╭" BOX_TR="╮" BOX_BL="╰" BOX_BR="╯" BOX_H="─" BOX_V="│"
  SYM_OK="✓" SYM_OFF="○" SYM_BULLET="•"
fi

hr_line() {
  local w="${1:-66}" out=""
  printf -v out '%*s' "$w" ''
  printf '%s' "${out// /$BOX_H}"
}

box_line() {
  local bc="$1" tc="$2" text="$3" inner="${4:-66}"
  local pad=$(( inner - 2 - ${#text} ))
  (( pad < 0 )) && pad=0
  printf '%s%s%s  %s%s%s%*s%s%s%s\n' \
    "$bc" "$BOX_V" "$C_RESET" "$tc" "$text" "$C_RESET" "$pad" "" "$bc" "$BOX_V" "$C_RESET"
}

section() {
  local tag="$1" title="$2"
  local prefix=" [${tag}] ${title} "
  local rem=$(( 72 - ${#prefix} ))
  (( rem < 4 )) && rem=4
  echo
  printf '%s%s%s%s%s%s\n' "$C_CYAN" "$C_BOLD" "$prefix" "$C_RESET$C_DIM" "$(hr_line "$rem")" "$C_RESET"
}

cmd_row() {
  printf '  %s%-29s%s %s\n' "$C_CYAN" "$1" "$C_RESET" "$2"
}

is_shell_running() {
  local my_uid real_dir pid_dir comm cmd arg
  my_uid="$(id -u)"
  real_dir="$(readlink -f "$INSTALL_DIR" 2>/dev/null || printf '%s' "$INSTALL_DIR")"
  for pid_dir in /proc/[0-9]*; do
    [[ -r "$pid_dir/comm" && -r "$pid_dir/cmdline" ]] || continue
    [[ "$(stat -c %u "$pid_dir" 2>/dev/null || true)" == "$my_uid" ]] || continue
    read -r comm <"$pid_dir/comm" 2>/dev/null || continue
    [[ "$comm" == "qs" || "$comm" == "quickshell" ]] || continue
    cmd="$(tr '\0' ' ' <"$pid_dir/cmdline" 2>/dev/null || true)"
    [[ "$cmd" == *"greeter"* ]] && continue
    while IFS= read -r -d '' arg; do
      if [[ "$arg" == "$INSTALL_DIR" || "$arg" == "$INSTALL_DIR/"* \
         || "$arg" == "$real_dir" || "$arg" == "$real_dir/"* ]]; then
        return 0
      fi
    done <"$pid_dir/cmdline" 2>/dev/null || true
  done
  return 1
}

# ── Quick live status inspection (zero network, minimal forks) ──
cfg_file="${ABRICOS_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/abricos/mango_stacking/config.json}"
[[ ! -f "$cfg_file" && -f "$INSTALL_DIR/config.json" ]] && cfg_file="$INSTALL_DIR/config.json"
mango_abricos="${XDG_CONFIG_HOME:-$HOME/.config}/mango_conf/cfg/abricos-quickshell.conf"

active_theme="Nord Frost (default)"
if [[ -f "$cfg_file" ]]; then
  parsed_theme="$(sed -n 's/.*"themePreset"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$cfg_file" | head -n1 || true)"
  [[ -n "$parsed_theme" ]] && active_theme="$parsed_theme"
fi

shell_status="${C_DIM}${SYM_OFF} not running${C_RESET}"
if is_shell_running; then
  shell_status="${C_GREEN}${SYM_OK} running${C_RESET}"
fi

greeter_status="${C_DIM}${SYM_OFF} not installed${C_RESET}"
if [[ -d "/usr/share/abricos-greeter" ]]; then
  greeter_status="${C_GREEN}${SYM_OK} installed (greetd)${C_RESET}"
fi

# ── Banner ──────────────────────────────────────────────────────
rule="$(hr_line 70)"
echo
printf '%s%s%s%s%s\n' "$C_CYAN" "$BOX_TL" "$rule" "$BOX_TR" "$C_RESET"
box_line "$C_CYAN" "$C_BOLD" "Abricos (Mango Stacking)  -  Command Reference" 70
box_line "$C_CYAN" "$C_DIM"  "Quickshell bar, Start Menu, Desktop Widgets & Greeter (mango_stacking)" 70
printf '%s%s%s%s%s\n' "$C_CYAN" "$BOX_BL" "$rule" "$BOX_BR" "$C_RESET"
echo

printf '  %s%-14s%s %s\n'  "$C_DIM" "Shell status:" "$C_RESET" "$shell_status"
printf '  %s%-14s%s %s\n'  "$C_DIM" "Active theme:" "$C_RESET" "$active_theme"
printf '  %s%-14s%s %s\n'  "$C_DIM" "Login screen:" "$C_RESET" "$greeter_status"
printf '  %s%-14s%s %s\n'  "$C_DIM" "Install dir:"  "$C_RESET" "$INSTALL_DIR"
printf '  %s%-14s%s %s\n'  "$C_DIM" "Config file:"  "$C_RESET" "$cfg_file"

# ── Section 1: CLI Commands ─────────────────────────────────────
section "1" "CLI Commands"
cmd_row "abricos"                                "Session-aware dispatcher (mango_stacking / mango / wayfire)"
cmd_row "abricos-mango_stacking"                 "Start Abricos (Mango Stacking) in foreground (Ctrl+C stops)"
cmd_row "abricos-mango_stacking -d"              "Start in background daemon mode"
cmd_row "abricos-mango_stacking kill"            "Stop the running Abricos (Mango Stacking) instance"
cmd_row "abricos-mango_stacking log -f"          "Stream live Quickshell logs"
cmd_row "abricos-mango_stacking config"          "Print path to your single shareable config.json"
cmd_row "abricos-mango_stacking files"           "Print key shell, config & greeter paths (also: abricos files)"
cmd_row "abricos-mango_stacking export [file]"   "Export clean shareable config (incl. custom themes)"
cmd_row "abricos-mango_stacking import <file>"   "Import a shared config.json & live-reload Abricos"
cmd_row "abricos-mango_stacking update"          "Pull latest updates from GitHub (mango_stacking) & restart"
cmd_row "abricos-mango_stacking screenshot"      "Screenshot tool (region | copy | full | all | window | edit)"
cmd_row "abricos-mango_stacking greeter"         "Set up Abricos Login Manager with greetd (--disable)"
cmd_row "abricos-mango_stacking greeter-preview" "Preview the login screen safely (Esc to close)"
cmd_row "abricos-mango_stacking uninstall"       "Remove Abricos (Mango Stacking) (--keep-config, -y)"
cmd_row "abricos-mango_stacking help"            "Display this command & shortcut reference"

# ── Section 2: IPC Actions ──────────────────────────────────────
section "2" "IPC Actions  (abricos-mango_stacking ipc call bar <action>)"
cmd_row "toggleMenu <name>"      "Toggle drawer: start, settings, quickSettings, launcher,"
cmd_row ""                       "               clipboard, volume, network, bluetooth,"
cmd_row ""                       "               battery, brightness, notifications"
cmd_row "toggleAudio"            "Toggle Quick Settings with inline Audio Control expanded"
cmd_row "togglePower"            "Toggle centered floating power overlay"
cmd_row "nextWorkspace / prevWorkspace" "Cycle active workspace forward / backward"
cmd_row "launchDock <1..9>"      "Activate or launch pinned dock app #1..#9"
cmd_row "toggleWidgets"          "Show or hide desktop background widgets"
cmd_row "toggleWidgetsLock"      "Lock / unlock dragging desktop widgets"
cmd_row "resetWidgets"           "Reset desktop widget positions & sizes to defaults"
cmd_row "volumeUp / volumeDown"  "Adjust volume by ±5% with on-screen OSD"
cmd_row "toggleMute"             "Mute / unmute audio output with OSD"
cmd_row "brightnessUp / Down"    "Adjust laptop backlight by ±5% with OSD"
cmd_row "applyPreset <name>"     "Switch active color theme preset immediately"
cmd_row "setScale <0.5..2.0>"    "Set global UI scale factor (bar, menus, dock, widgets)"
cmd_row "clearNotifications"     "Clear notification history (also: clearClipboard)"

# ── Section 3: Default Keybinds ─────────────────────────────────
section "3" "Default mango_stacking Keybinds  (${mango_abricos})"
printf '  %s%-18s%s %-24s  %s%-18s%s %s\n' \
  "$C_BOLD" "Super (tap)"   "$C_RESET" "Start Menu" \
  "$C_BOLD" "Super + Tab"   "$C_RESET" "Next Workspace"
printf '  %s%-18s%s %-24s  %s%-18s%s %s\n' \
  "$C_BOLD" "Super + D"     "$C_RESET" "App Launcher" \
  "$C_BOLD" "Super + V"     "$C_RESET" "Clipboard History"
printf '  %s%-18s%s %-24s  %s%-18s%s %s\n' \
  "$C_BOLD" "Super + Esc"   "$C_RESET" "Bar Settings" \
  "$C_BOLD" "Super + P"     "$C_RESET" "Power Overlay"
printf '  %s%-18s%s %-24s  %s%-18s%s %s\n' \
  "$C_BOLD" "Super+Shift+S" "$C_RESET" "Region Screenshot" \
  "$C_BOLD" "Super+Shift+Tab" "$C_RESET" "Previous Workspace"
printf '  %s%-18s%s %-24s  %s%-18s%s %s\n' \
  "$C_BOLD" "Super + H"     "$C_RESET" "Notification History" \
  "$C_BOLD" "Super + A"     "$C_RESET" "Quick Settings"
printf '  %s%-18s%s %-24s  %s%-18s%s %s\n' \
  "$C_BOLD" "Super+Ctrl+V"  "$C_RESET" "Audio Control" \
  "$C_BOLD" "Ctrl+Shift+1..9" "$C_RESET" "Dock App 1..9"

# ── Footer Tips ─────────────────────────────────────────────────
echo
printf '%s%s%s%s%s\n' "$C_DIM" "$BOX_TL" "$rule" "$BOX_TR" "$C_RESET"
box_line "$C_DIM" "$C_RESET" "${SYM_BULLET} Desktop widgets live in Start Menu -> Theme (under Widgets)." 70
box_line "$C_DIM" "$C_RESET" "${SYM_BULLET} Settings & custom themes: ~/.config/abricos/mango_stacking/config.json" 70
box_line "$C_DIM" "$C_RESET" "${SYM_BULLET} 'abricos' dispatches to the active session variant automatically." 70
printf '%s%s%s%s%s\n' "$C_DIM" "$BOX_BL" "$rule" "$BOX_BR" "$C_RESET"
echo
