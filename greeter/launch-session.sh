#!/usr/bin/env bash
# Wayland user-session launcher invoked by greetd after Abricos Greeter authenticates a user.
# Runs as the logged-in user (after greetd sources /etc/profile and ~/.profile).
# Usage: launch-session.sh [wayland] <exec-string-or-argv...>

set -u

# Accept optional flags (`--autologin` from greetd [initial_session], legacy `wayland` token).
autologin=0
while [[ "${1:-}" == "--autologin" || "${1:-}" == "wayland" ]]; do
  [[ "$1" == "--autologin" ]] && autologin=1
  shift
done

state_dir="${ABRICOS_GREETER_STATE:-/var/lib/abricos-greeter}"
err_file="$state_dir/last-error"
[[ -w "$err_file" || -w "$state_dir" ]] && rm -f "$err_file" 2>/dev/null || true

log_dir="${XDG_STATE_HOME:-$HOME/.local/state}/abricos-greeter"
log_file="$log_dir/session.log"
if ! mkdir -p -m 700 "$log_dir" 2>/dev/null; then
  log_file="/tmp/abricos-session-$(id -u).log"
fi

record_error() {
  local msg="$1"
  msg="${msg//$'\r'/}"
  msg="${msg//$'\n'/ }"
  msg="${msg:0:180}"
  printf '[abricos-session] ERROR: %s\n' "$msg" >>"$log_file" 2>/dev/null || true
  command -v logger >/dev/null 2>&1 && logger -t abricos-session -- "$msg" 2>/dev/null || true
  if [[ -w "$state_dir" ]]; then
    local tmp_err
    tmp_err="$(mktemp "$state_dir/.last-error.XXXXXX" 2>/dev/null || true)"
    if [[ -n "$tmp_err" ]]; then
      printf '%s\n%s\n' "$(date +%s)" "$msg" >"$tmp_err" 2>/dev/null || true
      chmod 644 "$tmp_err" 2>/dev/null || true
      mv -f "$tmp_err" "$err_file" 2>/dev/null || rm -f "$tmp_err" 2>/dev/null || true
    fi
  fi
}

# Never inherit a stale display socket (would trick Wayland compositors into nested mode).
unset WAYLAND_DISPLAY DISPLAY
export XDG_SESSION_TYPE=wayland

if [[ -z "${XDG_RUNTIME_DIR:-}" ]]; then
  uid="$(id -u)"
  if [[ -d "/run/user/$uid" && -w "/run/user/$uid" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$uid"
  fi
fi
if [[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" && -S "${XDG_RUNTIME_DIR:-/nonexistent}/bus" ]]; then
  export DBUS_SESSION_BUS_ADDRESS="unix:path=${XDG_RUNTIME_DIR}/bus"
fi

# Wait briefly if the greeter's compositor is still releasing DRM/seat (0ms when already gone).
if command -v pgrep >/dev/null 2>&1; then
  i=0
  while (( i < 40 )) && pgrep -u greeter -x 'mango_stacking|mango|wayfire|cage' >/dev/null 2>&1; do
    sleep 0.03
    i=$((i + 1))
  done
  (( i > 0 )) && sleep 0.03
fi

# Fast-path argv parsing without spawning python3 for standard unquoted Exec= lines (e.g. `mango_stacking`, `wayfire`, `mango`).
declare -a argv=()
if (( $# == 0 )); then
  if command -v mango_stacking >/dev/null 2>&1; then
    argv=(mango_stacking)
  elif command -v wayfire >/dev/null 2>&1; then
    argv=(wayfire)
  elif command -v mango >/dev/null 2>&1; then
    argv=(mango)
  else
    argv=(mango_stacking)
  fi
elif (( $# > 1 )); then
  argv=("$@")
else
  raw_exec="$1"
  if [[ "$raw_exec" != *\"* && "$raw_exec" != *\'* && "$raw_exec" != *\\* ]]; then
    read -r -a argv <<<"$raw_exec"
  elif command -v python3 >/dev/null 2>&1; then
    mapfile -d '' -t argv < <(
      python3 - "$raw_exec" <<'PY'
import shlex, sys
try:
    parts = shlex.split(sys.argv[1])
except ValueError:
    parts = sys.argv[1].split()
for p in parts:
    sys.stdout.write(p + "\0")
PY
    )
  else
    read -r -a argv <<<"$raw_exec"
  fi
fi

# Apply any leading VAR=val assignments from custom .desktop Exec= lines.
while (( ${#argv[@]} > 1 )) && [[ "${argv[0]}" =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; do
  export "${argv[0]}"
  argv=("${argv[@]:1}")
done

write_log_header() {
  {
    printf '=== abricos-session %s ===\n' "$(date -Iseconds 2>/dev/null || date)"
    printf 'user=%s type=wayland autologin=%d cmd=%s\n' "${USER:-$(id -un)}" "$autologin" "${argv[*]:-}"
    printf 'XDG_VTNR=%s XDG_SEAT=%s XDG_RUNTIME_DIR=%s XDG_SESSION_TYPE=%s XDG_CURRENT_DESKTOP=%s\n' \
      "${XDG_VTNR:-unset}" "${XDG_SEAT:-unset}" "${XDG_RUNTIME_DIR:-unset}" \
      "${XDG_SESSION_TYPE:-unset}" "${XDG_CURRENT_DESKTOP:-unset}"
  } >"$log_file" 2>/dev/null || true
}

bin="${argv[0]:-}"
if [[ -z "$bin" ]]; then
  write_log_header
  record_error "Empty session command"
  exit 1
fi

resolved="$(command -v -- "$bin" 2>/dev/null || true)"
if [[ -z "$resolved" ]]; then
  write_log_header
  record_error "Session command not found: $bin"
  exit 127
fi

comp_base="$(basename "$resolved")"
case "$comp_base" in
  wayfire)
    default_current="wayfire:wlroots"
    default_session="wayfire"
    ;;
  mango_stacking)
    default_current="mango:wlroots"
    default_session="mango_stacking"
    ;;
  mango)
    default_current="mango:wlroots"
    default_session="mango"
    ;;
  *)
    default_current="${comp_base}:wlroots"
    default_session="$comp_base"
    ;;
esac
export XDG_CURRENT_DESKTOP="${XDG_CURRENT_DESKTOP:-$default_current}"
export XDG_SESSION_DESKTOP="${XDG_SESSION_DESKTOP:-$default_session}"
export DESKTOP_SESSION="${DESKTOP_SESSION:-$default_session}"

write_log_header

# Cold-boot auto-login skips the greeter, so high-refresh DisplayPort monitors can lock on
# "Input Not Supported" if MangoWM jumps straight from boot fbcon/KD_TEXT to a custom high-refresh
# monitor_rule on VT1. Run a brief safe-EDID warmup (mirroring the greeter's DRM init)
# before starting the full desktop session.
warmup_sec="${QUICKY_AUTOLOGIN_WARMUP:-0.9}"
if (( autologin )) && [[ "$warmup_sec" != "0" && ( "$comp_base" == "mango" || "$comp_base" == "mango_stacking" ) ]]; then
  warmup_dir="$(mktemp -d /tmp/abricos-autologin-warmup.XXXXXX 2>/dev/null || true)"
  if [[ -n "$warmup_dir" ]]; then
    printf 'animations=0\nenable_hotarea=0\n' >"$warmup_dir/mango.conf"
    WLR_SCENE_DISABLE_DIRECT_SCANOUT=1 "$resolved" -c "$warmup_dir/mango.conf" >/dev/null 2>&1 &
    w_pid=$!
    sleep "$warmup_sec" 2>/dev/null || sleep 1
    if kill -0 "$w_pid" 2>/dev/null; then
      kill -TERM "$w_pid" 2>/dev/null || true
      i=0
      while (( i < 20 )) && kill -0 "$w_pid" 2>/dev/null; do
        sleep 0.05
        i=$((i + 1))
      done
      kill -KILL "$w_pid" 2>/dev/null || true
    fi
    wait "$w_pid" 2>/dev/null || true
    rm -rf "$warmup_dir" 2>/dev/null || true
    sleep 0.15
  fi
fi

declare -a run_cmd=("$resolved" "${argv[@]:1}")
# On non-systemd systems without a user D-Bus socket, start a session bus.
if [[ ! -d /run/systemd/system && -z "${DBUS_SESSION_BUS_ADDRESS:-}" && ! -S "${XDG_RUNTIME_DIR:-/nonexistent}/bus" && "$(basename "$resolved")" != "dbus-run-session" ]] \
    && command -v dbus-run-session >/dev/null 2>&1; then
  run_cmd=(dbus-run-session -- "${run_cmd[@]}")
fi

# Run in foreground so stdin stays attached to the VT and signals behave identically to TTY launch.
# Route long-lived session stdout/stderr via systemd-cat (which execs directly into journald with
# automatic log rotation) so desktop apps cannot grow session.log without bound.
start_ts="$(date +%s)"
rc=0
use_journal=0
if [[ -S /run/systemd/journal/stdout ]] && command -v systemd-cat >/dev/null 2>&1; then
  use_journal=1
  systemd-cat -t abricos-session -- "${run_cmd[@]}" || rc=$?
else
  "${run_cmd[@]}" >>"$log_file" 2>&1 || rc=$?
fi
elapsed=$(( $(date +%s) - start_ts ))

if (( rc != 0 && elapsed < 8 )); then
  last_line=""
  if (( use_journal )) && command -v journalctl >/dev/null 2>&1; then
    last_line="$(
      journalctl "_UID=$(id -u)" -t abricos-session --since "@$start_ts" -n 10 --no-pager -o cat 2>/dev/null \
        | sed -E $'s/\x1b\\[[0-9;]*[[:alpha:]]//g' \
        | awk 'NF { line = $0 } END { print line }'
    )"
  else
    last_line="$(
      tail -n +4 "$log_file" 2>/dev/null \
        | sed -E $'s/\x1b\\[[0-9;]*[[:alpha:]]//g' \
        | awk 'NF { line = $0 } END { print line }'
    )"
  fi
  if [[ -n "$last_line" ]]; then
    record_error "Session exited ($rc): $last_line"
  elif (( use_journal )); then
    record_error "Session exited immediately ($rc) — see journalctl -t abricos-session"
  else
    record_error "Session exited immediately ($rc) — see $log_file"
  fi
elif (( rc == 0 || elapsed >= 8 )); then
  [[ -w "$err_file" || -w "$state_dir" ]] && rm -f "$err_file" 2>/dev/null || true
fi

exit "$rc"
