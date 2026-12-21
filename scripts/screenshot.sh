#!/usr/bin/env bash
# Built-in Wayland screenshot helper for abricos-shell (MangoWM / wlroots).
#
# Dependencies (all in Arch official `extra` repo — no AUR required):
#   grim         capture screen pixels
#   slurp        interactive region selector
#   hyprpicker   freeze screen during selection (official Arch alternative to wayfreeze)
#   wl-clipboard copy PNG to clipboard (feeds Abricos's RAM clipboard history)
#   libnotify    desktop notification with screenshot thumbnail
#
# Usage:
#   abricos screenshot [region|copy|full|all|window|edit]
#
# Modes:
#   region  (default) freeze screen, select area, copy to clipboard + save to ~/Pictures/Screenshots
#   copy    freeze screen, select area, copy to clipboard only (saves nothing to disk)
#   full    capture the focused monitor, copy to clipboard + save
#   all     capture all monitors, copy to clipboard + save
#   window  capture the focused MangoWM window, copy to clipboard + save
#   edit    freeze screen, select area, open in satty/swappy if installed (else save + copy)
#
# Environment:
#   ABRICOS_SCREENSHOT_DIR     override save directory (default: ~/Pictures/Screenshots)
#   ABRICOS_SCREENSHOT_FREEZE  set to 0 to disable screen freeze during region selection

set -euo pipefail

mode="${1:-region}"
case "$mode" in
  -h|--help|help)
    cat <<'EOF'
Usage: abricos screenshot [mode]

Modes:
  region  (default) Freeze screen, select area, copy to clipboard + save PNG
  copy    Freeze screen, select area, copy to clipboard only (no file saved)
  full    Capture focused monitor, copy to clipboard + save PNG
  all     Capture all monitors, copy to clipboard + save PNG
  window  Capture focused MangoWM window, copy to clipboard + save PNG
  edit    Freeze screen, select area, annotate with satty/swappy (if installed)

Pressing the screenshot hotkey again while selecting cancels cleanly.
Environment:
  ABRICOS_SCREENSHOT_DIR     Save folder (default: ~/Pictures/Screenshots)
  ABRICOS_SCREENSHOT_FREEZE  Set to 0 to skip freezing during region selection
EOF
    exit 0
    ;;
  region|copy|full|screen|all|window|edit|annotate) ;;
  *)
    echo "Unknown screenshot mode: $mode (try: abricos screenshot --help)" >&2
    exit 2
    ;;
esac

if [[ -n "${XDG_RUNTIME_DIR:-}" && -d "${XDG_RUNTIME_DIR:-}" && -w "${XDG_RUNTIME_DIR:-}" ]]; then
  RUNTIME_DIR="$XDG_RUNTIME_DIR"
else
  RUNTIME_DIR="/tmp/abricos-screenshot-$(id -u)"
  mkdir -p -m 700 "$RUNTIME_DIR"
fi
PID_FILE="$RUNTIME_DIR/abricos-screenshot.pid"
FREEZE_PID_FILE="$RUNTIME_DIR/abricos-screenshot-freeze.pid"

freeze_pid=""
slurp_pid=""
slurp_out=""
tmp_file=""
fifo_dir=""
cleaned=0

notify() {
  local title="$1" body="$2" icon="${3:-}" urgency="${4:-normal}"
  command -v notify-send >/dev/null 2>&1 || return 0
  local args=(-a "Abricos" -u "$urgency")
  [[ -n "$icon" ]] && args+=(-i "$icon")
  notify-send "${args[@]}" "$title" "$body" >/dev/null 2>&1 || true
}

fail() {
  local msg="$1"
  echo "abricos screenshot: $msg" >&2
  notify "Screenshot failed" "$msg" "" critical
  exit 1
}

require_cmd() {
  local cmd="$1" pkg="$2"
  command -v "$cmd" >/dev/null 2>&1 || fail "Missing '$cmd' (install '$pkg' or run 'abricos update')."
}

stop_slurp() {
  if [[ -n "$slurp_pid" ]]; then
    kill "$slurp_pid" 2>/dev/null || true
    wait "$slurp_pid" 2>/dev/null || true
    slurp_pid=""
  fi
}

stop_freeze() {
  if [[ -n "$freeze_pid" ]]; then
    kill "$freeze_pid" 2>/dev/null || true
    wait "$freeze_pid" 2>/dev/null || true
    freeze_pid=""
  fi
  if [[ -f "$PID_FILE" ]] && [[ "$(cat "$PID_FILE" 2>/dev/null || true)" == "$$" ]]; then
    rm -f "$FREEZE_PID_FILE"
  fi
}

release_pid_file() {
  if [[ -f "$PID_FILE" ]] && [[ "$(cat "$PID_FILE" 2>/dev/null || true)" == "$$" ]]; then
    rm -f "$PID_FILE" "$FREEZE_PID_FILE"
  fi
}

cleanup() {
  (( cleaned )) && return
  cleaned=1
  stop_slurp
  stop_freeze
  [[ -n "$slurp_out" ]] && rm -f "$slurp_out"
  [[ -n "$tmp_file" ]] && rm -f "$tmp_file"
  [[ -n "$fifo_dir" ]] && rm -rf "$fifo_dir"
  release_pid_file
}

# If a screenshot selection is already active, pressing the hotkey again cancels it cleanly.
cancel_existing() {
  [[ -f "$PID_FILE" ]] || return 1
  local old_pid="" cmd_str=""
  read -r old_pid <"$PID_FILE" 2>/dev/null || return 1
  if [[ "$old_pid" =~ ^[0-9]+$ ]] && kill -0 "$old_pid" 2>/dev/null \
     && [[ -r "/proc/$old_pid/cmdline" ]]; then
    cmd_str="$(tr '\0' ' ' <"/proc/$old_pid/cmdline" 2>/dev/null || true)"
    if [[ "$cmd_str" == *"screenshot.sh"* ]]; then
      if [[ -f "$FREEZE_PID_FILE" ]]; then
        local old_freeze="" f_cmd=""
        read -r old_freeze <"$FREEZE_PID_FILE" 2>/dev/null || true
        if [[ "$old_freeze" =~ ^[0-9]+$ && -r "/proc/$old_freeze/cmdline" ]] \
           && [[ "$(stat -c %u "/proc/$old_freeze" 2>/dev/null || true)" == "$(id -u)" ]]; then
          f_cmd="$(tr '\0' ' ' <"/proc/$old_freeze/cmdline" 2>/dev/null || true)"
          if [[ "$f_cmd" == *"hyprpicker"* || "$f_cmd" == *"wayfreeze"* ]]; then
            kill "$old_freeze" 2>/dev/null || true
          fi
        fi
      fi
      kill -TERM "$old_pid" 2>/dev/null || true
      rm -f "$PID_FILE" "$FREEZE_PID_FILE"
      return 0
    fi
  fi
  rm -f "$PID_FILE" "$FREEZE_PID_FILE"
  return 1
}

if cancel_existing; then
  exit 0
fi

trap cleanup EXIT
trap 'cleanup; exit 130' INT
trap 'cleanup; exit 143' TERM
printf '%s\n' "$$" >"$PID_FILE"

resolve_save_dir() {
  if [[ -n "${ABRICOS_SCREENSHOT_DIR:-}" ]]; then
    printf '%s\n' "$ABRICOS_SCREENSHOT_DIR"
    return
  fi
  local pics=""
  if command -v xdg-user-dir >/dev/null 2>&1; then
    pics="$(xdg-user-dir PICTURES 2>/dev/null || true)"
  fi
  [[ -z "$pics" ]] && pics="${XDG_PICTURES_DIR:-$HOME/Pictures}"
  printf '%s/Screenshots\n' "${pics%/}"
}

next_save_path() {
  local dir base path n=1
  dir="$(resolve_save_dir)"
  mkdir -p "$dir"
  base="screenshot-$(date +%Y-%m-%d_%H-%M-%S)"
  path="$dir/$base.png"
  while [[ -e "$path" ]]; do
    path="$dir/$base-$n.png"
    n=$((n + 1))
  done
  printf '%s\n' "$path"
}

pretty_path() {
  local p="$1"
  if [[ "$p" == "$HOME/"* ]]; then
    printf '~/%s' "${p#"$HOME/"}"
  else
    printf '%s' "$p"
  fi
}

copy_image() {
  local file="$1"
  if command -v wl-copy >/dev/null 2>&1; then
    wl-copy --type image/png <"$file" >/dev/null 2>&1 || return 1
    return 0
  fi
  return 1
}

start_freeze() {
  [[ "${ABRICOS_SCREENSHOT_FREEZE:-1}" == "0" ]] && return 0

  if command -v hyprpicker >/dev/null 2>&1; then
    hyprpicker -r -z >/dev/null 2>&1 &
    freeze_pid=$!
    printf '%s\n' "$freeze_pid" >"$FREEZE_PID_FILE"
    # Wait for hyprpicker's overlay layer to register before starting slurp so slurp
    # maps on top and receives pointer drag + Escape first.
    local layers="" i=0
    if command -v mmsg >/dev/null 2>&1 && layers="$(mmsg get all-layers 2>/dev/null)"; then
      while (( i < 24 )); do
        kill -0 "$freeze_pid" 2>/dev/null || break
        if grep -qi "hyprpicker" <<<"$layers"; then
          sleep 0.04
          break
        fi
        sleep 0.025
        layers="$(mmsg get all-layers 2>/dev/null || true)"
        i=$((i + 1))
      done
    else
      sleep 0.2
    fi
  elif command -v wayfreeze >/dev/null 2>&1; then
    local fifo_path="" q_fifo=""
    fifo_dir="$(mktemp -d "$RUNTIME_DIR/abricos-wayfreeze.XXXXXX")"
    fifo_path="$fifo_dir/ready.fifo"
    mkfifo -m 600 "$fifo_path"
    printf -v q_fifo '%q' "$fifo_path"
    wayfreeze --after-freeze-timeout 100 --after-freeze-cmd "printf 'ok\n' > $q_fifo" >/dev/null 2>&1 &
    freeze_pid=$!
    printf '%s\n' "$freeze_pid" >"$FREEZE_PID_FILE"
    read -r -t 1 <>"$fifo_path" || true
    rm -rf "$fifo_dir"
    fifo_dir=""
  fi
}

# Captures a frozen region into $1; returns 1 if the user cancelled selection.
capture_region() {
  local target="$1"
  require_cmd grim grim
  require_cmd slurp slurp

  start_freeze

  slurp_out="$(mktemp "$RUNTIME_DIR/abricos-slurp.XXXXXX")"
  local rc=0
  slurp -d -b '#00000055' -c '#ffffffcc' -w 2 >"$slurp_out" 2>/dev/null &
  slurp_pid=$!
  wait "$slurp_pid" || rc=$?
  slurp_pid=""

  local geom=""
  [[ -f "$slurp_out" ]] && read -r geom <"$slurp_out" || true
  rm -f "$slurp_out"
  slurp_out=""

  if (( rc != 0 )) || [[ -z "$geom" ]]; then
    stop_freeze
    return 1
  fi

  # Let slurp's border finish unmapping while the freeze layer still holds the frame.
  sleep 0.05
  grim -g "$geom" "$target" || { stop_freeze; fail "grim failed to capture region."; }
  stop_freeze
  return 0
}

focused_output() {
  command -v mmsg >/dev/null 2>&1 || return 0
  local json=""
  json="$(mmsg get all-monitors 2>/dev/null || true)"
  [[ -n "$json" ]] || return 0
  if command -v jq >/dev/null 2>&1; then
    jq -r '.monitors[]? | select(.active == true) | .name // empty' <<<"$json" 2>/dev/null | head -n1 || true
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c 'import json,sys
try:
    d = json.load(sys.stdin)
    for m in d.get("monitors", []):
        if m.get("active") and m.get("name"):
            print(m["name"])
            break
except Exception:
    pass' <<<"$json" 2>/dev/null || true
  fi
}

focused_window_geometry() {
  command -v mmsg >/dev/null 2>&1 || return 0
  local json=""
  json="$(mmsg get focusing-client 2>/dev/null || true)"
  [[ -n "$json" ]] || return 0
  if command -v jq >/dev/null 2>&1; then
    jq -r 'select(.width != null and .height != null and .width > 0 and .height > 0) | "\(.x),\(.y) \(.width)x\(.height)"' <<<"$json" 2>/dev/null | head -n1 || true
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c 'import json,sys
try:
    c = json.load(sys.stdin)
    x, y, w, h = c.get("x"), c.get("y"), c.get("width"), c.get("height")
    if None not in (x, y, w, h) and int(w) > 0 and int(h) > 0:
        print(f"{int(x)},{int(y)} {int(w)}x{int(h)}")
except Exception:
    pass' <<<"$json" 2>/dev/null || true
  fi
}

finish_saved() {
  local file="$1" label="${2:-Screenshot saved}"
  local shown
  shown="$(pretty_path "$file")"
  if copy_image "$file"; then
    notify "$label" "Copied & saved to $shown" "$file"
  else
    notify "$label" "Saved to $shown" "$file"
  fi
}

case "$mode" in
  region)
    tmp_file="$(mktemp "$RUNTIME_DIR/abricos-shot.XXXXXX.png")"
    capture_region "$tmp_file" || exit 0
    file="$(next_save_path)"
    cp "$tmp_file" "$file"
    rm -f "$tmp_file"
    tmp_file=""
    finish_saved "$file"
    ;;
  copy)
    require_cmd wl-copy wl-clipboard
    tmp_file="$(mktemp "$RUNTIME_DIR/abricos-shot.XXXXXX.png")"
    capture_region "$tmp_file" || exit 0
    copy_image "$tmp_file" || fail "wl-copy failed to copy screenshot."
    notify "Screenshot copied" "Region copied to clipboard"
    ;;
  full|screen)
    require_cmd grim grim
    file="$(next_save_path)"
    out="$(focused_output || true)"
    if [[ -n "$out" ]]; then
      grim -o "$out" "$file" || fail "grim failed on output $out."
    else
      grim "$file" || fail "grim failed to capture screen."
    fi
    finish_saved "$file"
    ;;
  all)
    require_cmd grim grim
    file="$(next_save_path)"
    grim "$file" || fail "grim failed to capture displays."
    finish_saved "$file"
    ;;
  window)
    require_cmd grim grim
    geom="$(focused_window_geometry || true)"
    [[ -n "$geom" ]] || fail "No focused window found via mmsg."
    file="$(next_save_path)"
    grim -g "$geom" "$file" || fail "grim failed to capture focused window."
    finish_saved "$file"
    ;;
  edit|annotate)
    tmp_file="$(mktemp "$RUNTIME_DIR/abricos-shot.XXXXXX.png")"
    capture_region "$tmp_file" || exit 0
    release_pid_file
    file="$(next_save_path)"
    if command -v satty >/dev/null 2>&1; then
      satty --filename "$tmp_file" --output-filename "$file" --early-exit || true
      if [[ -f "$file" ]]; then
        finish_saved "$file" "Annotated screenshot saved"
      fi
    elif command -v swappy >/dev/null 2>&1; then
      swappy -f "$tmp_file" -o "$file" || true
      if [[ -f "$file" ]]; then
        finish_saved "$file" "Annotated screenshot saved"
      fi
    else
      cp "$tmp_file" "$file"
      rm -f "$tmp_file"
      tmp_file=""
      copy_image "$file" || true
      notify "Screenshot saved" "Saved to $(pretty_path "$file") (install 'satty' to annotate)" "$file"
    fi
    ;;
esac
