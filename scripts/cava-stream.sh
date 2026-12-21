#!/usr/bin/env bash
# Streams raw ASCII bar levels (0..100, ';'-delimited) from cava.
set -euo pipefail

command -v cava >/dev/null 2>&1 || exit 127

bars="${1:-28}"
fps="${2:-45}"
[[ "$bars" =~ ^[1-9][0-9]*$ ]] || bars=28
[[ "$fps" =~ ^[1-9][0-9]*$ ]] || fps=45

method=""
if command -v pactl >/dev/null 2>&1 && info="$(timeout 1 pactl info 2>/dev/null)"; then
  if grep -qi "PipeWire" <<<"$info"; then
    method="pipewire"
  else
    method="pulse"
  fi
elif [[ -S "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/pipewire-0" ]]; then
  method="pipewire"
fi

run_dir="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}"
[[ -d "$run_dir" && -w "$run_dir" ]] || run_dir="/tmp"
cfg="$(mktemp "$run_dir/abricos-cava.XXXXXX")"
cava_pid=""
stopping=0

cleanup() {
  if [[ -n "$cava_pid" ]]; then
    kill "$cava_pid" 2>/dev/null || true
    wait "$cava_pid" 2>/dev/null || true
    cava_pid=""
  fi
  rm -f -- "$cfg"
}
on_signal() {
  stopping=1
  cleanup
  exit 0
}
trap cleanup EXIT
trap on_signal INT TERM HUP

write_cfg() {
  local m="$1"
  {
    printf '[general]\nframerate = %s\nbars = %s\nautosens = 1\n' "$fps" "$bars"
    if [[ -n "$m" ]]; then
      printf '\n[input]\nmethod = %s\nsource = auto\n' "$m"
    fi
    cat <<'EOF'

[output]
method = raw
channels = mono
mono_option = average
raw_target = /dev/stdout
data_format = ascii
ascii_max_range = 100
bar_delimiter = 59
frame_delimiter = 10

[smoothing]
noise_reduction = 77
EOF
  } >"$cfg"
}

run_once() {
  write_cfg "$1"
  cava -p "$cfg" &
  cava_pid=$!
  local rc=0
  wait "$cava_pid" || rc=$?
  cava_pid=""
  return "$rc"
}

start_ts="$(date +%s)"
if ! run_once "$method"; then
  (( stopping )) && exit 0
  if [[ "$method" == "pipewire" ]] && (( $(date +%s) - start_ts <= 2 )); then
    run_once "pulse"
  else
    exit 1
  fi
fi
