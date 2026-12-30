#!/usr/bin/env bash
# Entrypoint invoked by greetd ([default_session] command) as the `greeter` user.
# Starts a supported Wayland compositor (mango, wayfire, or cage) to host run-qs.sh.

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

try_compositor() {
  local name="$1"
  case "$name" in
    mango_stacking)
      if command -v mango_stacking >/dev/null 2>&1 && [[ -r /etc/abricos-greeter/mango.conf ]]; then
        exec >"$XDG_RUNTIME_DIR/greeter-compositor.log" 2>&1
        export WLR_SCENE_DISABLE_DIRECT_SCANOUT=1
        export ABRICOS_GREETER_COMP=mango_stacking
        export ABRICOS_GREETER_COMP_PID="$$"
        export ABRICOS_GREETER_MANGO_PID="$$"
        export QUICKY_GREETER_MANGO_PID="$$"
        exec mango_stacking -c /etc/abricos-greeter/mango.conf
      fi
      ;;
    mango)
      if command -v mango >/dev/null 2>&1 && [[ -r /etc/abricos-greeter/mango.conf ]]; then
        # Park compositor logs off VT1 so wlroots/libseat messages never flash on the console.
        exec >"$XDG_RUNTIME_DIR/greeter-compositor.log" 2>&1
        # Avoid driver-sensitive direct scan-out glitches on multi-monitor greeter sessions
        # and stick to each output's safe EDID mode (desktop MangoWM applies custom refresh rules).
        export WLR_SCENE_DISABLE_DIRECT_SCANOUT=1
        export ABRICOS_GREETER_COMP=mango
        export ABRICOS_GREETER_COMP_PID="$$"
        export ABRICOS_GREETER_MANGO_PID="$$"
        export QUICKY_GREETER_MANGO_PID="$$"
        exec mango -c /etc/abricos-greeter/mango.conf
      fi
      ;;
    wayfire)
      if command -v wayfire >/dev/null 2>&1 && [[ -r /etc/abricos-greeter/wayfire.ini ]]; then
        exec >"$XDG_RUNTIME_DIR/greeter-compositor.log" 2>&1
        export WLR_SCENE_DISABLE_DIRECT_SCANOUT=1
        export ABRICOS_GREETER_COMP=wayfire
        export ABRICOS_GREETER_COMP_PID="$$"
        export WAYFIRE_CONFIG_FILE=/etc/abricos-greeter/wayfire.ini
        exec wayfire -c /etc/abricos-greeter/wayfire.ini
      fi
      ;;
    cage)
      if command -v cage >/dev/null 2>&1; then
        exec >"$XDG_RUNTIME_DIR/greeter-compositor.log" 2>&1
        export ABRICOS_GREETER_COMP=cage
        export ABRICOS_GREETER_COMP_PID="$$"
        exec cage -s -- /usr/share/abricos-greeter/run-qs.sh
      fi
      ;;
  esac
}

preferred="${ABRICOS_GREETER_COMPOSITOR:-}"
if [[ -z "$preferred" && -r /etc/abricos-greeter/compositor ]]; then
  read -r preferred _ < /etc/abricos-greeter/compositor || true
fi
preferred="${preferred//$'\r'/}"
if [[ -n "$preferred" ]]; then
  try_compositor "$preferred"
fi

for comp in mango_stacking mango wayfire cage; do
  try_compositor "$comp"
done

# Safety net: if no greeter compositor is available, drop to agreety (keeping TTY stdio) instead of looping.
if command -v agreety >/dev/null 2>&1; then
  exec agreety --cmd /bin/sh
fi
exit 1
