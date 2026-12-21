#!/usr/bin/env bash
# Applies a Wayland desktop wallpaper via swaybg without black-screen flicker.
set -euo pipefail

img="${1:-}"
mode="${2:-fill}"

if [[ -z "$img" ]]; then
  echo "Usage: $0 <image_path> [mode]" >&2
  exit 2
fi

if [[ "$img" == "~/"* ]]; then
  img="$HOME/${img#\~/}"
fi

if [[ ! -f "$img" ]]; then
  echo "Wallpaper image not found: $img" >&2
  exit 1
fi

if ! command -v swaybg >/dev/null 2>&1; then
  echo "swaybg is not installed (install package 'swaybg' to apply wallpapers)" >&2
  exit 127
fi

lock_base="${XDG_RUNTIME_DIR:-/tmp}"
[[ -d "$lock_base" && -w "$lock_base" ]] || lock_base="/tmp"
lock_file="$lock_base/abricos-wallpaper-$(id -u).lock"
if command -v flock >/dev/null 2>&1; then
  exec 9>"$lock_file"
  flock -w 5 9 || true
fi

old_pids="$(pgrep -u "$(id -u)" -x swaybg 2>/dev/null || true)"

new_pid=""
if command -v setsid >/dev/null 2>&1; then
  setsid swaybg -i "$img" -m "$mode" </dev/null >/dev/null 2>&1 9>&- &
  new_pid=$!
else
  nohup swaybg -i "$img" -m "$mode" </dev/null >/dev/null 2>&1 9>&- &
  new_pid=$!
fi

sleep 0.25

if [[ -n "$new_pid" ]] && ! kill -0 "$new_pid" 2>/dev/null; then
  echo "swaybg exited immediately while applying: $img" >&2
  exit 1
fi

if [[ -n "$old_pids" ]]; then
  for pid in $old_pids; do
    [[ "$pid" == "$new_pid" ]] && continue
    kill "$pid" 2>/dev/null || true
  done
fi
