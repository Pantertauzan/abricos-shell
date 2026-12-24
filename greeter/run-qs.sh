#!/usr/bin/env bash
# Runs the Abricos Quickshell greeter in the foreground and immediately quits the greeter
# compositor once Quickshell exits after Greetd.launch(), so greetd starts the user's session cleanly.

set -u
export PATH="/usr/local/bin:/usr/bin:/bin:${PATH:-}"

qs_log="${XDG_RUNTIME_DIR:-/tmp}/abricos-greeter-qs.log"
start_ts="$(date +%s)"
rc=0
qs -p /usr/share/abricos-greeter >"$qs_log" 2>&1 || rc=$?
elapsed=$(( $(date +%s) - start_ts ))

# Back off briefly on immediate crash so greetd cannot spin DRM in a tight loop.
if (( rc != 0 && elapsed < 2 )); then
  sleep 1
fi

# Terminate THIS greeter compositor cleanly right away.
comp="${ABRICOS_GREETER_COMP:-mango}"
comp_pid="${ABRICOS_GREETER_COMP_PID:-${ABRICOS_GREETER_MANGO_PID:-${QUICKY_GREETER_MANGO_PID:-}}}"
if [[ -n "$comp_pid" ]]; then
  kill -TERM "$comp_pid" 2>/dev/null || true
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    kill -0 "$comp_pid" 2>/dev/null || exit 0
    sleep 0.02
  done
  if [[ "$comp" == "mango" ]]; then
    mmsg dispatch quit >/dev/null 2>&1 || mmsg -d quit >/dev/null 2>&1 || true
  fi
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    kill -0 "$comp_pid" 2>/dev/null || exit 0
    sleep 0.05
  done
  kill -KILL "$comp_pid" 2>/dev/null || true
else
  if [[ "$comp" == "mango" ]]; then
    mmsg dispatch quit >/dev/null 2>&1 || mmsg -d quit >/dev/null 2>&1 || true
    sleep 0.1
  fi
  pkill -u "$(id -u)" -x "$comp" >/dev/null 2>&1 || true
  sleep 0.2
  pkill -KILL -u "$(id -u)" -x "$comp" >/dev/null 2>&1 || true
fi
