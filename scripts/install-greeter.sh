#!/usr/bin/env bash
# Installs and enables Quicky Login Manager (greetd + Quickshell greeter).
#
# Usage:
#   install-greeter.sh --detect-only
#   install-greeter.sh --install <shell_dir> [target_user]
#   install-greeter.sh --update-files <shell_dir> [target_user]
#   install-greeter.sh --disable

set -euo pipefail

ROOT="${GREETER_ROOT:-}"
SHARE_DIR="${ROOT}/usr/share/quicky-greeter"
ETC_QUICKY="${ROOT}/etc/quicky-greeter"
ETC_GREETD="${ROOT}/etc/greetd"
STATE_DIR="${ROOT}/var/lib/quicky-greeter"
DROPIN_DIR="${ROOT}/etc/systemd/system/greetd.service.d"
SYSTEMD_ETC="${ROOT}/etc/systemd/system"

KNOWN_DMS=(
  sddm.service
  gdm.service
  lightdm.service
  ly.service
  ly@tty1.service
  ly@tty2.service
  lxdm.service
  slim.service
  emptty.service
  plasma-login-manager.service
  greetd.service
)

run_root() {
  if [[ -n "$ROOT" ]] || (( EUID == 0 )); then
    "$@"
  else
    sudo "$@"
  fi
}

# Lists enabled/active display manager services (excluding greetd unless --include-greetd is passed).
detect_dms() {
  local include_greetd="${1:-0}"
  declare -A found=()
  local dm target base

  # 1. Inspect display-manager.service symlink (works even in chroot/sandbox).
  if [[ -L "$SYSTEMD_ETC/display-manager.service" ]]; then
    target="$(readlink "$SYSTEMD_ETC/display-manager.service" 2>/dev/null || true)"
    base="$(basename "$target")"
    [[ -n "$base" ]] && found["$base"]=1
  fi

  # 2. Query systemd if running (skip in sandbox GREETER_ROOT tests).
  if [[ -z "$ROOT" && -d /run/systemd/system ]] && command -v systemctl >/dev/null 2>&1; then
    for dm in "${KNOWN_DMS[@]}"; do
      if systemctl is-enabled --quiet "$dm" 2>/dev/null || systemctl is-active --quiet "$dm" 2>/dev/null; then
        found["$dm"]=1
      fi
    done
  else
    # Sandbox/offline check via systemd wants directories.
    for dm in "${KNOWN_DMS[@]}"; do
      if [[ -L "$SYSTEMD_ETC/multi-user.target.wants/$dm" || -L "$SYSTEMD_ETC/graphical.target.wants/$dm" ]]; then
        found["$dm"]=1
      fi
    done
  fi

  for dm in "${!found[@]}"; do
    if (( ! include_greetd )) && [[ "$dm" == "greetd.service" ]]; then
      continue
    fi
    printf '%s\n' "$dm"
  done | sort
}

_TMP_FILES=()
cleanup_tmp() {
  (( ${#_TMP_FILES[@]} > 0 )) && rm -f "${_TMP_FILES[@]}" 2>/dev/null || true
}
trap cleanup_tmp EXIT

make_tmp() {
  local f
  f="$(mktemp)"
  _TMP_FILES+=("$f")
  printf '%s' "$f"
}

emit_mango_greeter_conf() {
  cat <<'MANGO_GREETER'
# Minimal MangoWM configuration dedicated to Quicky Login Manager (greetd).
animations=0
xwayland_persistence=0
enable_hotarea=0
cursor_size=24
exec_once=/usr/share/quicky-greeter/run-qs.sh
MANGO_GREETER
}

emit_greetd_dropin() {
  cat <<'PLYMOUTH_DROPIN'
# Managed by quicky-shell: wait for Plymouth and DRM card nodes before starting the greeter compositor.
[Unit]
After=plymouth-quit-wait.service

[Service]
ExecStartPre=/usr/bin/sh -c 'command -v plymouth >/dev/null 2>&1 && plymouth quit >/dev/null 2>&1 || true; i=0; while [ -e /run/plymouth/pid ] && [ "$i" -lt 50 ]; do sleep 0.1; i=$((i+1)); done; i=0; while [ ! -e /dev/dri/card0 ] && [ ! -e /dev/dri/card1 ] && [ "$i" -lt 40 ]; do sleep 0.1; i=$((i+1)); done'
PLYMOUTH_DROPIN
}

greeter_needs_update() {
  local shell_dir="$1"
  [[ -f "$shell_dir/greeter/shell.qml" ]] || return 1
  [[ -d "$SHARE_DIR" ]] || return 0

  # Stale QML files in installed greeter dir?
  local old
  for old in "$SHARE_DIR"/*.qml; do
    [[ -f "$old" ]] || continue
    [[ -f "$shell_dir/greeter/$(basename "$old")" ]] || return 0
  done

  # QML files & qmldir
  local f base dst
  for f in "$shell_dir/greeter"/*.qml "$shell_dir/greeter/qmldir"; do
    [[ -f "$f" ]] || continue
    dst="$SHARE_DIR/$(basename "$f")"
    [[ -f "$dst" ]] && cmp -s "$f" "$dst" || return 0
  done

  # Greeter launcher scripts
  for base in list-env.sh launch.sh run-qs.sh launch-session.sh; do
    f="$shell_dir/greeter/$base"
    [[ -f "$f" ]] || continue
    dst="$SHARE_DIR/$base"
    [[ -f "$dst" && -x "$dst" ]] && cmp -s "$f" "$dst" || return 0
  done

  # Assets (icons, wallpapers, mascot)
  if [[ -d "$shell_dir/assets/icons" ]]; then
    [[ -d "$SHARE_DIR/assets/icons" ]] && diff -qr "$shell_dir/assets/icons" "$SHARE_DIR/assets/icons" >/dev/null 2>&1 || return 0
  fi
  if [[ -d "$shell_dir/assets/wallpapers" ]]; then
    [[ -d "$SHARE_DIR/assets/wallpapers" ]] && diff -qr "$shell_dir/assets/wallpapers" "$SHARE_DIR/assets/wallpapers" >/dev/null 2>&1 || return 0
  fi
  if [[ -f "$shell_dir/assets/mascot-cupcake.png" ]]; then
    [[ -f "$SHARE_DIR/assets/mascot-cupcake.png" ]] && cmp -s "$shell_dir/assets/mascot-cupcake.png" "$SHARE_DIR/assets/mascot-cupcake.png" || return 0
  fi

  # Generated mango greeter config & greetd Plymouth drop-in
  local tmp_cmp
  tmp_cmp="$(make_tmp)"
  emit_mango_greeter_conf >"$tmp_cmp"
  [[ -f "$ETC_QUICKY/mango.conf" ]] && cmp -s "$tmp_cmp" "$ETC_QUICKY/mango.conf" || return 0

  emit_greetd_dropin >"$tmp_cmp"
  [[ -f "$DROPIN_DIR/10-quicky-plymouth.conf" ]] && cmp -s "$tmp_cmp" "$DROPIN_DIR/10-quicky-plymouth.conf" || return 0

  return 1
}

install_greeter_files() {
  local shell_dir="$1"
  [[ -f "$shell_dir/greeter/shell.qml" ]] || { echo "Error: $shell_dir/greeter/shell.qml not found." >&2; exit 1; }

  run_root install -d -m 755 "$SHARE_DIR" "$SHARE_DIR/assets" "$ETC_QUICKY"

  # Remove stale QML files from older releases before installing the current set.
  local old
  for old in "$SHARE_DIR"/*.qml; do
    [[ -f "$old" ]] || continue
    [[ -f "$shell_dir/greeter/$(basename "$old")" ]] || run_root rm -f "$old"
  done

  local f
  for f in "$shell_dir/greeter"/*.qml "$shell_dir/greeter/qmldir"; do
    [[ -f "$f" ]] && run_root install -m 644 "$f" "$SHARE_DIR/$(basename "$f")"
  done
  for f in list-env.sh launch.sh run-qs.sh launch-session.sh; do
    [[ -f "$shell_dir/greeter/$f" ]] && run_root install -m 755 "$shell_dir/greeter/$f" "$SHARE_DIR/$f"
  done

  if [[ -d "$shell_dir/assets/icons" ]]; then
    run_root rm -rf "$SHARE_DIR/assets/icons"
    run_root cp -a "$shell_dir/assets/icons" "$SHARE_DIR/assets/icons"
    run_root chmod -R a+rX "$SHARE_DIR/assets/icons"
  fi
  if [[ -d "$shell_dir/assets/wallpapers" ]]; then
    run_root rm -rf "$SHARE_DIR/assets/wallpapers"
    run_root cp -a "$shell_dir/assets/wallpapers" "$SHARE_DIR/assets/wallpapers"
    run_root chmod -R a+rX "$SHARE_DIR/assets/wallpapers"
  fi
  if [[ -f "$shell_dir/assets/mascot-cupcake.png" ]]; then
    run_root install -m 644 "$shell_dir/assets/mascot-cupcake.png" "$SHARE_DIR/assets/mascot-cupcake.png"
  fi

  local tmp_mango
  tmp_mango="$(make_tmp)"
  emit_mango_greeter_conf >"$tmp_mango"
  run_root install -m 644 "$tmp_mango" "$ETC_QUICKY/mango.conf"
}

seed_initial_theme() {
  local shell_dir="$1" target_user="$2"
  local user_home=""
  user_home="$(getent passwd "$target_user" 2>/dev/null | cut -d: -f6 || true)"
  [[ -z "$user_home" ]] && user_home="$HOME"

  local variant="${QUICKY_VARIANT:-}"
  variant="${variant,,}"
  if [[ -z "$variant" ]]; then
    local sbase
    sbase="$(basename "$shell_dir")"
    case "${sbase,,}" in
      quicky-mango_stacking|quicky-mango-stacking) variant="mango_stacking" ;;
      quicky-mango)   variant="mango" ;;
      *)
        if [[ -f "$shell_dir/services/GreeterSyncService.qml" ]] && grep -q 'defaultSession:[[:space:]]*"mango_stacking"' "$shell_dir/services/GreeterSyncService.qml" 2>/dev/null; then
          variant="mango_stacking"
        elif [[ -f "$shell_dir/services/GreeterSyncService.qml" ]] && grep -q 'defaultSession:[[:space:]]*"mango"' "$shell_dir/services/GreeterSyncService.qml" 2>/dev/null; then
          variant="mango"
        elif [[ -f "${XDG_CONFIG_HOME:-$user_home/.config}/quicky/mango_stacking/config.json" ]]; then
          variant="mango_stacking"
        elif [[ -f "${XDG_CONFIG_HOME:-$user_home/.config}/quicky/mango/config.json" ]]; then
          variant="mango"
        elif command -v mango_stacking >/dev/null 2>&1; then
          variant="mango_stacking"
        elif command -v mango >/dev/null 2>&1; then
          variant="mango"
        else
          variant="mango_stacking"
        fi
        ;;
    esac
  fi

  local cfg_root="${XDG_CONFIG_HOME:-$user_home/.config}"
  local cfg="${QUICKY_CONFIG:-$cfg_root/quicky/$variant/config.json}"
  [[ ! -f "$cfg" && -f "$cfg_root/quicky/config.json" ]] && cfg="$cfg_root/quicky/config.json"
  [[ ! -f "$cfg" && -f "$shell_dir/config.json" ]] && cfg="$shell_dir/config.json"

  run_root install -d -m 755 "$STATE_DIR"
  if [[ -z "$ROOT" ]]; then
    local grp="greeter"
    getent group greeter >/dev/null 2>&1 || grp="$(id -gn "$target_user" 2>/dev/null || echo "$target_user")"
    run_root chown "$target_user:$grp" "$STATE_DIR"
  fi

  # Extract safe visual theme settings + current wallpaper from config.json (if present).
  local payload="" wall_src=""
  if command -v python3 >/dev/null 2>&1; then
    local out
    out="$(python3 - "$cfg" "$shell_dir" "$target_user" "$variant" <<'PY'
import json, os, pwd, sys
cfg_path, shell_dir, user, variant = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
defaults = {
    "themePreset": "Nord Frost",
    "colorIslandBg": "#1E2B52", "colorCardBg": "#28396B", "colorBadgeFill": "#6E8EF2",
    "colorAccent": "#A9C0FF", "colorBorder": "#4C64A8",
    "colorText": "#F2F5FF", "colorUrgent": "#F0646B",
    "fontFamily": "Noto Sans", "fontScale": 1.0, "islandRadius": 12, "badgeRadius": 12,
    "borderWidth": 1, "borderOpacity": 0.25, "windowOpacity": 1.0, "iconPack": "minimal",
    "animationsEnabled": True,
    "dateLanguage": "en",
    "themeWallpaper": "assets/wallpapers/blue.png"
}
loaded = {}
if os.path.isfile(cfg_path):
    try:
        with open(cfg_path, "r", encoding="utf-8") as f:
            d = json.load(f)
            if isinstance(d, dict):
                loaded = d
    except Exception:
        pass
out = {k: loaded.get(k, v) for k, v in defaults.items() if k != "themeWallpaper"}
out["loginMonitor"] = str(loaded.get("greeterMonitor") or "").strip()
cfg_user = str(loaded.get("greeterDefaultUser") or "").strip()
out["defaultUser"] = cfg_user if cfg_user else user
out["defaultSession"] = str(loaded.get("greeterDefaultSession") or "").strip() or variant
out["autoLogin"] = bool(loaded.get("greeterAutoLogin"))
raw_w = str(loaded.get("themeWallpaper") or "").strip()
if raw_w == "assets/wallpapers/pink.png":
    raw_w = "assets/wallpapers/cupcake.png"
if not raw_w:
    by_preset = {
        "Mockup Green": "assets/wallpapers/green.png",
        "Nord Frost": "assets/wallpapers/blue.png",
        "Stardust": "assets/wallpapers/sdc.png",
        "Cupcake": "assets/wallpapers/cupcake.png",
        "Black": "assets/wallpapers/black.png",
        "White": "assets/wallpapers/white.png",
        "SOAD": "assets/wallpapers/soad.png",
        "Californication": "assets/wallpapers/californication.png",
    }
    raw_w = by_preset.get(out["themePreset"], "assets/wallpapers/blue.png")
if raw_w.startswith("~/"):
    try:
        home_dir = pwd.getpwnam(user).pw_dir
    except KeyError:
        home_dir = os.path.expanduser("~")
    wall = os.path.join(home_dir, raw_w[2:])
elif raw_w.startswith("/"):
    wall = raw_w
else:
    wall = os.path.join(shell_dir, raw_w)
if not os.path.isfile(wall):
    wall = ""
print(wall)
print(json.dumps(out, indent=2))
PY
)"
    wall_src="$(head -n1 <<<"$out")"
    payload="$(tail -n +2 <<<"$out")"
  else
    wall_src="$shell_dir/assets/wallpapers/blue.png"
    payload="$(printf '{\n  "themePreset": "Nord Frost",\n  "defaultUser": "%s",\n  "defaultSession": "%s"\n}' "$target_user" "$variant")"
  fi

  QUICKY_GREETER_STATE="$STATE_DIR" QUICKY_GREETD_TOML="$ETC_GREETD/config.toml" \
    bash "$shell_dir/scripts/sync-greeter-theme.sh" "$payload" "$wall_src"
}

GREETD_WAS_INSTALLED=0
GREETD_NEW_DEPS=()
PREV_DMS_LIST=""
YES_MODE=0

ensure_greetd_installed() {
  [[ -n "$ROOT" ]] && return 0
  if command -v greetd >/dev/null 2>&1; then
    return 0
  fi
  echo "  Installing greetd..."
  local pre_pkgs="" post_pkgs="" dep=""
  if command -v pacman >/dev/null 2>&1; then
    pre_pkgs="$(pacman -Qq 2>/dev/null | sort || true)"
  fi
  local extra=()
  (( YES_MODE )) && extra+=(--noconfirm)
  if command -v paru >/dev/null 2>&1; then
    paru -S --needed "${extra[@]}" greetd
  elif command -v yay >/dev/null 2>&1; then
    yay -S --needed "${extra[@]}" greetd
  elif command -v pacman >/dev/null 2>&1; then
    run_root pacman -S --needed "${extra[@]}" greetd
  else
    echo "Error: cannot install greetd automatically (no paru/yay/pacman)." >&2
    exit 1
  fi
  GREETD_WAS_INSTALLED=1
  if [[ -n "$pre_pkgs" ]] && command -v pacman >/dev/null 2>&1; then
    post_pkgs="$(pacman -Qq 2>/dev/null | sort || true)"
    while IFS= read -r dep; do
      [[ -n "$dep" && "$dep" != "greetd" ]] && GREETD_NEW_DEPS+=("$dep")
    done < <(comm -13 <(printf '%s\n' "$pre_pkgs") <(printf '%s\n' "$post_pkgs") 2>/dev/null || true)
  fi
}

ensure_greeter_user() {
  [[ -n "$ROOT" ]] && return 0
  if ! id -u greeter >/dev/null 2>&1; then
    run_root systemd-sysusers 2>/dev/null || true
  fi
  if ! id -u greeter >/dev/null 2>&1; then
    run_root useradd -M -G video -s /usr/bin/nologin greeter
  fi
  local grp
  for grp in video input render seat; do
    if getent group "$grp" >/dev/null 2>&1; then
      run_root usermod -aG "$grp" greeter 2>/dev/null || true
    fi
  done
}

write_greetd_dropin() {
  run_root install -d -m 755 "$DROPIN_DIR"
  # Prevent Plymouth/wlroots DRM race on boot (especially dual-GPU & high-refresh DP Arch/CachyOS systems).
  local tmp_dropin
  tmp_dropin="$(make_tmp)"
  emit_greetd_dropin >"$tmp_dropin"
  run_root install -m 644 "$tmp_dropin" "$DROPIN_DIR/10-quicky-plymouth.conf"
}

write_greetd_config() {
  local target_user="${1:-}"
  run_root install -d -m 755 "$ETC_GREETD" "$DROPIN_DIR"
  if [[ -f "$ETC_GREETD/config.toml" ]] && ! grep -q "Managed by quicky-shell" "$ETC_GREETD/config.toml" 2>/dev/null; then
    local bak="$ETC_GREETD/config.toml.bak-$(date +%Y%m%d-%H%M%S)"
    echo "  Backing up existing greetd config to $bak"
    run_root cp "$ETC_GREETD/config.toml" "$bak"
  fi

  local tmp_cfg
  tmp_cfg="$(make_tmp)"
  cat >"$tmp_cfg" <<'GREETD_TOML'
# Managed by quicky-shell (Quicky Login Manager)
[terminal]
vt = 1

[default_session]
command = "/usr/share/quicky-greeter/launch.sh"
user = "greeter"
GREETD_TOML
  run_root install -m 644 "$tmp_cfg" "$ETC_GREETD/config.toml"
  if [[ -z "$ROOT" && -n "$target_user" ]] && id -u "$target_user" >/dev/null 2>&1; then
    run_root chown "$target_user:root" "$ETC_GREETD/config.toml" 2>/dev/null || true
  fi
  write_greetd_dropin
}

record_greeter_manifest() {
  local shell_dir="$1"
  local state_manifest="$STATE_DIR/install-manifest"
  local tmp_m dep
  tmp_m="$(make_tmp)"
  # Preserve earlier facts if greeter is re-installed over itself.
  if [[ -f "$state_manifest" ]]; then
    cat "$state_manifest" >"$tmp_m"
  fi
  if (( GREETD_WAS_INSTALLED )) && ! grep -qx 'PKG=greetd' "$tmp_m" 2>/dev/null; then
    printf 'PKG=greetd\n' >>"$tmp_m"
  fi
  for dep in "${GREETD_NEW_DEPS[@]+"${GREETD_NEW_DEPS[@]}"}"; do
    if ! grep -qx "DEP=$dep" "$tmp_m" 2>/dev/null && ! grep -qx "PKG=$dep" "$tmp_m" 2>/dev/null; then
      printf 'DEP=%s\n' "$dep" >>"$tmp_m"
    fi
  done
  if ! grep -q '^PREV_DMS=' "$tmp_m" 2>/dev/null; then
    printf 'PREV_DMS=%s\n' "$PREV_DMS_LIST" >>"$tmp_m"
  fi
  run_root install -m 644 "$tmp_m" "$state_manifest"
  if [[ -d "$shell_dir" && -w "$shell_dir" ]]; then
    if (( GREETD_WAS_INSTALLED )) && ! grep -qx 'PKG=greetd' "$shell_dir/.quicky-manifest" 2>/dev/null; then
      printf 'PKG=greetd\n' >>"$shell_dir/.quicky-manifest"
    fi
    for dep in "${GREETD_NEW_DEPS[@]+"${GREETD_NEW_DEPS[@]}"}"; do
      if ! grep -qx "DEP=$dep" "$shell_dir/.quicky-manifest" 2>/dev/null && ! grep -qx "PKG=$dep" "$shell_dir/.quicky-manifest" 2>/dev/null; then
        printf 'DEP=%s\n' "$dep" >>"$shell_dir/.quicky-manifest"
      fi
    done
  fi
}

switch_display_manager() {
  local other_dms=() dm
  while IFS= read -r dm; do
    [[ -n "$dm" ]] && other_dms+=("$dm")
  done < <(detect_dms 0)
  if (( ${#other_dms[@]} > 0 )); then
    local IFS=,
    PREV_DMS_LIST="${other_dms[*]}"
  fi

  if [[ -n "$ROOT" ]]; then
    # Sandbox verification mode: simulate disabling competing DM symlinks and enabling greetd.
    for dm in "${other_dms[@]+"${other_dms[@]}"}"; do
      rm -f "$SYSTEMD_ETC/multi-user.target.wants/$dm" "$SYSTEMD_ETC/graphical.target.wants/$dm"
      if [[ -L "$SYSTEMD_ETC/display-manager.service" ]] && [[ "$(basename "$(readlink "$SYSTEMD_ETC/display-manager.service")")" == "$dm" ]]; then
        rm -f "$SYSTEMD_ETC/display-manager.service"
      fi
      echo "  Disabled $dm"
    done
    mkdir -p "$SYSTEMD_ETC"
    ln -sfn /usr/lib/systemd/system/greetd.service "$SYSTEMD_ETC/display-manager.service"
    echo "  Enabled greetd.service"
    return 0
  fi

  if [[ ! -d /run/systemd/system ]] || ! command -v systemctl >/dev/null 2>&1; then
    echo "  Note: systemd not active; enable greetd.service manually when ready."
    return 0
  fi

  for dm in "${other_dms[@]+"${other_dms[@]}"}"; do
    echo "  Disabling competing login manager: $dm"
    run_root systemctl disable "$dm" || echo "  Warning: could not disable $dm automatically." >&2
  done

  run_root systemctl daemon-reload
  # Enable for next boot (never --now inside a live graphical session, which would kill it).
  run_root systemctl enable --force greetd.service
  echo "  Enabled greetd.service (takes effect on next reboot)."
}

# Parse optional --yes/-y flag anywhere in argv.
declare -a _pos=()
for _arg in "$@"; do
  case "$_arg" in
    -y|--yes) YES_MODE=1 ;;
    *) _pos+=("$_arg") ;;
  esac
done
set -- "${_pos[@]+"${_pos[@]}"}"

mode="${1:-}"
default_target_user="${SUDO_USER:-${USER:-$(id -un)}}"
case "$mode" in
  --detect-only)
    detect_dms 0
    ;;
  --install)
    shell_dir="${2:-}"
    target_user="${3:-$default_target_user}"
    [[ -n "$shell_dir" ]] || { echo "Usage: $0 --install <shell_dir> [user] [--yes]" >&2; exit 2; }
    ensure_greetd_installed
    ensure_greeter_user
    install_greeter_files "$shell_dir"
    write_greetd_config "$target_user"
    seed_initial_theme "$shell_dir" "$target_user"
    switch_display_manager
    record_greeter_manifest "$shell_dir"
    echo "  Quicky Login Manager installed. Recovery tip: press Ctrl+Alt+F2 for a TTY if needed."
    ;;
  --needs-update)
    shell_dir="${2:-}"
    [[ -n "$shell_dir" ]] || { echo "Usage: $0 --needs-update <shell_dir>" >&2; exit 2; }
    greeter_needs_update "$shell_dir"
    ;;
  --update-files)
    shell_dir="${2:-}"
    target_user="${3:-$default_target_user}"
    [[ -n "$shell_dir" ]] || { echo "Usage: $0 --update-files <shell_dir> [user]" >&2; exit 2; }
    [[ -d "$SHARE_DIR" ]] || exit 0
    install_greeter_files "$shell_dir"
    write_greetd_dropin
    if [[ -z "$ROOT" && -d /run/systemd/system ]] && command -v systemctl >/dev/null 2>&1; then
      run_root systemctl daemon-reload 2>/dev/null || true
    fi
    if [[ -z "$ROOT" && -f "$ETC_GREETD/config.toml" && -n "$target_user" ]] \
        && grep -q "Managed by quicky-shell" "$ETC_GREETD/config.toml" 2>/dev/null \
        && id -u "$target_user" >/dev/null 2>&1; then
      run_root chown "$target_user:root" "$ETC_GREETD/config.toml" 2>/dev/null || true
      run_root chmod 644 "$ETC_GREETD/config.toml" 2>/dev/null || true
    fi
    seed_initial_theme "$shell_dir" "$target_user"
    echo "  Updated Quicky Login Manager files and synced theme."
    ;;
  --disable)
    if [[ -z "$ROOT" && -d /run/systemd/system ]] && command -v systemctl >/dev/null 2>&1; then
      run_root systemctl disable greetd.service || true
      prev_dm=""
      if [[ -r "$STATE_DIR/install-manifest" ]]; then
        prev_line="$(grep '^PREV_DMS=' "$STATE_DIR/install-manifest" 2>/dev/null | tail -n1 || true)"
        prev_dm="${prev_line#PREV_DMS=}"
        prev_dm="${prev_dm%%,*}"
      fi
      if [[ -n "$prev_dm" ]]; then
        echo "  Disabled greetd.service. Re-enabling previous login manager: $prev_dm"
        run_root systemctl enable --force "$prev_dm" || echo "  Warning: could not re-enable $prev_dm automatically." >&2
      else
        echo "  Disabled greetd.service (no previous login manager recorded; next boot uses TTY or enable your preferred DM)."
      fi
    fi
    ;;
  *)
    echo "Usage: $0 --detect-only | --needs-update <shell_dir> | --install <shell_dir> [user] [--yes] | --update-files <shell_dir> [user] | --disable" >&2
    exit 2
    ;;
esac
