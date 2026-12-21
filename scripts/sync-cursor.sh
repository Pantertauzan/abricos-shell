#!/usr/bin/env bash
# Discovers installed XCursor/Wayland cursor themes and syncs cursor theme, size,
# and Windows-style middle-click button scrolling (with middle-click paste disabled)
# across MangoWM (~/.config/mango/cfg/abricos-cursor.conf), GTK 3/4, gsettings, and ~/.icons/default.
#
# Usage:
#   sync-cursor.sh list
#   sync-cursor.sh apply <theme_or_empty> <size_px> <middle_scroll_0_or_1>

set -euo pipefail

mode="${1:-}"

list_themes() {
  local base d id name line
  declare -A seen=()
  for base in \
    "${XDG_DATA_HOME:-$HOME/.local/share}/icons" \
    "$HOME/.icons" \
    "/usr/local/share/icons" \
    "/usr/share/icons"; do
    [[ -d "$base" ]] || continue
    for d in "$base"/*; do
      [[ -d "$d/cursors" ]] || continue
      id="$(basename "$d")"
      [[ "$id" == "default" || -n "${seen[$id]+x}" ]] && continue
      seen["$id"]=1
      name="$id"
      if [[ -r "$d/index.theme" ]]; then
        while IFS= read -r line || [[ -n "$line" ]]; do
          line="${line%$'\r'}"
          if [[ "$line" == Name=* ]]; then
            name="${line#Name=}"
            [[ -n "$name" ]] || name="$id"
            break
          fi
        done < "$d/index.theme"
      fi
      printf '%s\t%s\n' "$id" "$name"
    done
  done | LC_ALL=C sort -f -k2,2
}

update_gtk_ini() {
  local ini="$1" theme="$2" size="$3" mid="$4"
  local paste_val="true"
  (( mid == 1 )) && paste_val="false"
  mkdir -p "$(dirname "$ini")"
  local tmp
  tmp="$(mktemp "${ini}.XXXXXX")"
  if [[ -f "$ini" ]]; then
    awk -v th="$theme" -v sz="$size" -v pv="$paste_val" '
      BEGIN { in_s=0; saw_s=0; d_th=0; d_sz=0; d_pv=0 }
      /^\[Settings\][[:space:]]*$/ { in_s=1; saw_s=1; print; next }
      /^\[/ {
        if (in_s) {
          if (th != "" && !d_th) print "gtk-cursor-theme-name=" th
          if (!d_sz) print "gtk-cursor-theme-size=" sz
          if (!d_pv) print "gtk-enable-primary-paste=" pv
        }
        in_s=0; print; next
      }
      in_s && /^[[:space:]]*gtk-cursor-theme-name[[:space:]]*=/ {
        if (th != "") { print "gtk-cursor-theme-name=" th; d_th=1 }
        next
      }
      in_s && /^[[:space:]]*gtk-cursor-theme-size[[:space:]]*=/ {
        print "gtk-cursor-theme-size=" sz; d_sz=1; next
      }
      in_s && /^[[:space:]]*gtk-enable-primary-paste[[:space:]]*=/ {
        print "gtk-enable-primary-paste=" pv; d_pv=1; next
      }
      { print }
      END {
        if (!saw_s) {
          print "[Settings]"
          if (th != "") print "gtk-cursor-theme-name=" th
          print "gtk-cursor-theme-size=" sz
          print "gtk-enable-primary-paste=" pv
        } else if (in_s) {
          if (th != "" && !d_th) print "gtk-cursor-theme-name=" th
          if (!d_sz) print "gtk-cursor-theme-size=" sz
          if (!d_pv) print "gtk-enable-primary-paste=" pv
        }
      }
    ' "$ini" >"$tmp"
  else
    {
      printf '[Settings]\n'
      [[ -n "$theme" ]] && printf 'gtk-cursor-theme-name=%s\n' "$theme"
      printf 'gtk-cursor-theme-size=%s\n' "$size"
      printf 'gtk-enable-primary-paste=%s\n' "$paste_val"
    } >"$tmp"
  fi
  if [[ ! -f "$ini" ]] || ! (command -v cmp >/dev/null 2>&1 && cmp -s "$tmp" "$ini"); then
    mv -f "$tmp" "$ini"
  else
    rm -f "$tmp"
  fi
}

append_line_once() {
  local file="$1" pattern="$2" line="$3"
  if [[ -f "$file" ]] && grep -Eq "$pattern" "$file"; then
    return 1
  fi
  if [[ -s "$file" && "$(tail -c 1 "$file" | wc -l)" -eq 0 ]]; then
    printf '\n' >>"$file"
  fi
  printf '%s\n' "$line" >>"$file"
  return 0
}

sync_default_index() {
  local dir="$1" theme="$2"
  local idx="$dir/index.theme"
  if [[ -n "$theme" ]]; then
    mkdir -p "$dir"
    printf '# Managed by Abricos\n[Icon Theme]\nName=Default\nComment=Default Cursor Theme\nInherits=%s\n' "$theme" >"$idx"
  elif [[ -f "$idx" ]] && grep -q '# Managed by Abricos' "$idx" 2>/dev/null; then
    rm -f "$idx"
  fi
}

case "$mode" in
  list)
    list_themes
    ;;
  apply)
    shift
    force_reload=0
    if [[ "${1:-}" == "--force" ]]; then
      force_reload=1
      shift
    fi
    theme="${1:-}"
    size="${2:-24}"
    mid="${3:-0}"
    [[ "$size" =~ ^[0-9]+$ ]] || size=24
    (( size < 12 )) && size=12
    (( size > 96 )) && size=96
    [[ "$mid" == "1" ]] || mid=0
    # Reject unsafe characters in theme identifier (allow spaces/parens used by icon packs).
    if [[ -n "$theme" && ! "$theme" =~ ^[A-Za-z0-9._\ +\(\)-]+$ ]]; then
      echo "Invalid cursor theme name: $theme" >&2
      exit 2
    fi

    cfg_root="${XDG_CONFIG_HOME:-$HOME/.config}"
    data_root="${XDG_DATA_HOME:-$HOME/.local/share}"
    mango_dir="$cfg_root/mango"
    cfg_dir="$mango_dir/cfg"
    cursor_file="$cfg_dir/abricos-cursor.conf"
    abricos_file="$cfg_dir/abricos-quickshell.conf"
    main_file="$mango_dir/config.conf"
    if [[ "$mango_dir" == "$HOME/.config/mango" ]]; then
      cursor_source="source = ~/.config/mango/cfg/abricos-cursor.conf"
    else
      cursor_source="source = $cursor_file"
    fi

    mkdir -p "$cfg_dir"
    tmp_c="$(mktemp "$cfg_dir/.abricos-cursor.XXXXXX")"
    trap 'rm -f "$tmp_c"' EXIT

    {
      printf '# Auto-generated by Abricos (Start Menu -> Theme -> Cursor).\n'
      printf 'cursor_size=%d\n' "$size"
      printf 'env=XCURSOR_SIZE,%d\n' "$size"
      if [[ -n "$theme" ]]; then
        printf 'cursor_theme=%s\n' "$theme"
        printf 'env=XCURSOR_THEME,%s\n' "$theme"
      fi
      if (( mid == 1 )); then
        printf 'disable_middle_paste=1\n'
        printf 'mouse_scroll_method=4\n'
        printf 'mouse_scroll_button=274\n'
      else
        printf 'disable_middle_paste=0\n'
      fi
    } >"$tmp_c"

    changed=0
    if append_line_once "$abricos_file" '^[[:space:]]*source[[:space:]]*=.*abricos-cursor\.conf([[:space:]]|$)' "$cursor_source"; then
      changed=1
    fi
    if [[ -f "$main_file" ]]; then
      if append_line_once "$main_file" '^[[:space:]]*source[[:space:]]*=.*abricos-quickshell\.conf([[:space:]]|$)' 'source = ./cfg/abricos-quickshell.conf'; then
        changed=1
      fi
      # Also source abricos-cursor.conf at the end of config.conf so it overrides any earlier cursor_theme/cursor_size lines.
      if append_line_once "$main_file" '^[[:space:]]*source[[:space:]]*=.*abricos-cursor\.conf([[:space:]]|$)' "$cursor_source"; then
        changed=1
      fi
    fi
    if [[ ! -f "$cursor_file" ]] || ! (command -v cmp >/dev/null 2>&1 && cmp -s "$tmp_c" "$cursor_file"); then
      mv -f "$tmp_c" "$cursor_file"
      changed=1
    fi

    # Sync both XCursor default fallback locations (used by Wayland, Qt, Electron, and XWayland apps).
    sync_default_index "$HOME/.icons/default" "$theme"
    sync_default_index "$data_root/icons/default" "$theme"

    # Sync systemd user environment.d so future logins & D-Bus-activated apps inherit cursor settings.
    envd_file="$cfg_root/environment.d/90-abricos-cursor.conf"
    mkdir -p "$cfg_root/environment.d"
    {
      printf '# Managed by Abricos\n'
      printf 'XCURSOR_SIZE=%d\n' "$size"
      [[ -n "$theme" ]] && printf 'XCURSOR_THEME=%s\n' "$theme"
    } >"$envd_file"

    # Push live environment variables into the active D-Bus / systemd user session for newly launched apps.
    export XCURSOR_SIZE="$size"
    if [[ -n "$theme" ]]; then
      export XCURSOR_THEME="$theme"
      command -v dbus-update-activation-environment >/dev/null 2>&1 \
        && dbus-update-activation-environment --systemd XCURSOR_THEME XCURSOR_SIZE >/dev/null 2>&1 || true
      command -v systemctl >/dev/null 2>&1 \
        && systemctl --user import-environment XCURSOR_THEME XCURSOR_SIZE >/dev/null 2>&1 || true
    else
      command -v dbus-update-activation-environment >/dev/null 2>&1 \
        && dbus-update-activation-environment --systemd XCURSOR_SIZE >/dev/null 2>&1 || true
      command -v systemctl >/dev/null 2>&1 \
        && systemctl --user import-environment XCURSOR_SIZE >/dev/null 2>&1 || true
      command -v systemctl >/dev/null 2>&1 \
        && systemctl --user unset-environment XCURSOR_THEME >/dev/null 2>&1 || true
    fi

    # Sync XWayland cursor properties when xrdb is available.
    if [[ -n "${DISPLAY:-}" ]] && command -v xrdb >/dev/null 2>&1; then
      {
        printf 'Xcursor.size: %d\n' "$size"
        [[ -n "$theme" ]] && printf 'Xcursor.theme: %s\n' "$theme"
      } | xrdb -merge >/dev/null 2>&1 || true
    fi

    # Sync GTK 3/4 and gsettings (if installed) so client-rendered cursors and GTK middle-click paste match.
    update_gtk_ini "$cfg_root/gtk-3.0/settings.ini" "$theme" "$size" "$mid"
    update_gtk_ini "$cfg_root/gtk-4.0/settings.ini" "$theme" "$size" "$mid"
    if command -v gsettings >/dev/null 2>&1; then
      if [[ -n "$theme" ]]; then
        gsettings set org.gnome.desktop.interface cursor-theme "$theme" >/dev/null 2>&1 || true
      else
        gsettings reset org.gnome.desktop.interface cursor-theme >/dev/null 2>&1 || true
      fi
      gsettings set org.gnome.desktop.interface cursor-size "$size" >/dev/null 2>&1 || true
      if (( mid == 1 )); then
        gsettings set org.gnome.desktop.interface gtk-enable-primary-paste false >/dev/null 2>&1 || true
      else
        gsettings set org.gnome.desktop.interface gtk-enable-primary-paste true >/dev/null 2>&1 || true
      fi
    fi

    reloaded=0
    if (( changed || force_reload )) && command -v mmsg >/dev/null 2>&1 && [[ -n "${MANGO_INSTANCE_SIGNATURE:-}" ]]; then
      if mmsg dispatch reload_config >/dev/null 2>&1; then
        reloaded=1
      fi
    fi

    label="${theme:-System Default}"
    if (( reloaded )); then
      printf 'Applied %s (%dpx) — open apps update on restart.\n' "$label" "$size"
    else
      printf 'Saved %s (%dpx) — reload MangoWM or restart apps to apply.\n' "$label" "$size"
    fi
    ;;
  *)
    echo "Usage: $0 list | apply [--force] <theme> <size> <middle_scroll_0_or_1>" >&2
    exit 2
    ;;
esac
