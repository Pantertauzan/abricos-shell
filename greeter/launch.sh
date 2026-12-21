#!/usr/bin/env bash
# Entrypoint invoked by greetd ([default_session] command) as the `greeter` user.
# Starts MangoWM with the dedicated greeter config, which runs run-qs.sh.

set -u

export PATH="/usr/local/bin:/usr/bin:/bin:${PATH:-}"
export QT_QPA_PLATFORM=wayland
export QT_WAYLAND_DISABLE_WINDOWDECORATION=1
export QS_DISABLE_CRASH_HANDLER=1
export XDG_SESSION_TYPE=wayland
export ABRICOS_GREETER_STATE="${ABRICOS_GREETER_STATE:-/var/lib/abricos-greeter}"
unset WAYLAND_DISPLAY DISPLAY

if [[ -z "${XDG_RUNTIME_DIR:-}" || ! -d "${XDG_RUNTIME_DIR:-}" || ! -w "${XDG_RUNTIME_DIR:-}" ]]; then
  XDG_RUNTIME_DIR="$(mktemp -d /tmp/abricos-greeter-runtime.XXXXXX)"
  chmod 700 "$XDG_RUNTIME_DIR" 2>/dev/null || true
  export XDG_RUNTIME_DIR
fi

if [[ -z "${HOME:-}" || ! -d "${HOME:-}" || ! -w "${HOME:-}" ]]; then
  export HOME="$XDG_RUNTIME_DIR/home"
  export XDG_CACHE_HOME="$XDG_RUNTIME_DIR/cache"
  export XDG_CONFIG_HOME="$XDG_RUNTIME_DIR/config"
  export XDG_DATA_HOME="$XDG_RUNTIME_DIR/data"
  export XDG_STATE_HOME="$XDG_RUNTIME_DIR/state"
  mkdir -p -m 700 "$HOME" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_STATE_HOME" 2>/dev/null || true
fi

if command -v mango >/dev/null 2>&1 && [[ -r /etc/abricos-greeter/mango.conf ]]; then
  # Park compositor logs off VT1 so wlroots/libseat messages never flash on the console.
  exec >"$XDG_RUNTIME_DIR/greeter-compositor.log" 2>&1
  # Avoid driver-sensitive direct scan-out glitches on multi-monitor greeter sessions
  # and stick to each output's safe EDID mode (desktop MangoWM applies custom refresh rules).
  export WLR_SCENE_DISABLE_DIRECT_SCANOUT=1
  export ABRICOS_GREETER_MANGO_PID="$$"
  export QUICKY_GREETER_MANGO_PID="$$"
  exec mango -c /etc/abricos-greeter/mango.conf
fi

# Safety net: if mango is missing, drop to agreety (keeping TTY stdio) instead of looping.
if command -v agreety >/dev/null 2>&1; then
  exec agreety --cmd /bin/sh
fi
exit 1
