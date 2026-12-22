#!/usr/bin/env bash
# Streams raw ASCII bar levels (0..100, ';'-delimited) from cava.
set -euo pipefail

bars="${1:-28}"
fps="${2:-45}"
method_override="${3:-}"
[[ "$bars" =~ ^[1-9][0-9]*$ ]] || bars=28
[[ "$fps" =~ ^[1-9][0-9]*$ ]] || fps=45

detect_method() {
  case "$method_override" in
    pipewire|pulse)
      printf '%s\n' "$method_override"
      return 0
      ;;
  esac

  local info=""
  if command -v pactl >/dev/null 2>&1 && info="$(timeout 1 pactl info 2>/dev/null)"; then
    if grep -qi "PipeWire" <<<"$info"; then
      printf 'pipewire\n'
    else
      printf 'pulse\n'
    fi
  elif [[ -S "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/pipewire-0" ]]; then
    printf 'pipewire\n'
  elif [[ -S "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/pulse/native" ]]; then
    printf 'pulse\n'
  fi
  return 0
}

write_cfg() {
  local m="$1"
  printf '[general]\nframerate = %s\nbars = %s\nautosens = 0\nsensitivity = 120\n' "$fps" "$bars"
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
monstercat = 1
waves = 0
noise_reduction = 55
EOF
}

if [[ "${CAVA_STREAM_DRY_RUN:-0}" == "1" ]]; then
  write_cfg "$(detect_method)"
  exit 0
fi

command -v cava >/dev/null 2>&1 || exit 127

method="$(detect_method)"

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

run_once() {
  write_cfg "$1" >"$cfg"
  cava -p "$cfg" &
  cava_pid=$!
  local rc=0
  wait "$cava_pid" || rc=$?
  cava_pid=""
  return "$rc"
}

candidates=()
case "$method" in
  pipewire) candidates=("pipewire" "pulse" "") ;;
  pulse)    candidates=("pulse" "pipewire" "") ;;
  *)        candidates=("" "pipewire" "pulse") ;;
esac

for m in "${candidates[@]}"; do
  start_ts="$(date +%s)"
  if run_once "$m"; then
    exit 0
  fi
  if (( stopping )); then
    exit 0
  fi
  if (( $(date +%s) - start_ts > 3 )); then
    exit 1
  fi
done
exit 1
