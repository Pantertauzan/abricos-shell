#!/usr/bin/env bash
# Syncs Abricos's active visual theme, wallpaper, login monitor, default user,
# date language, and greetd auto-login ([initial_session]) into /var/lib/abricos-greeter/ and /etc/greetd/config.toml.
set -euo pipefail

strict=0
apply_autologin=0
while [[ "${1:-}" == --* ]]; do
  case "$1" in
    --strict) strict=1; shift ;;
    --apply-autologin) apply_autologin=1; shift ;;
    *) break ;;
  esac
done

state_dir="${ABRICOS_GREETER_STATE:-/var/lib/abricos-greeter}"
greetd_toml="${ABRICOS_GREETD_TOML:-/etc/greetd/config.toml}"
payload="${1:-}"
wall_src="${2:-}"

[[ -n "$payload" ]] || exit 0

tmp_w=""
tmp_j=""
tmp_g=""
cleanup() {
  [[ -n "$tmp_w" ]] && rm -f -- "$tmp_w" 2>/dev/null || true
  [[ -n "$tmp_j" ]] && rm -f -- "$tmp_j" 2>/dev/null || true
  [[ -n "$tmp_g" ]] && rm -f -- "$tmp_g" 2>/dev/null || true
}
trap cleanup EXIT

state_ok=0
if [[ -d "$state_dir" && -w "$state_dir" ]]; then
  state_ok=1
fi

if (( state_ok )); then
  wall_dst=""
  if [[ -n "$wall_src" && -f "$wall_src" && -r "$wall_src" ]]; then
    wall_dst="$state_dir/wallpaper.img"
    same=0
    if [[ -f "$wall_dst" ]] && command -v cmp >/dev/null 2>&1 && cmp -s -- "$wall_src" "$wall_dst"; then
      same=1
    fi
    if (( ! same )); then
      tmp_w="$(mktemp "$state_dir/.wall.XXXXXX")"
      cp -- "$wall_src" "$tmp_w"
      chmod 644 -- "$tmp_w"
      mv -f -- "$tmp_w" "$wall_dst"
      tmp_w=""
    fi
  else
    rm -f -- "$state_dir/wallpaper.img" 2>/dev/null || true
  fi

  target_user=""
  if command -v python3 >/dev/null 2>&1; then
    target_user="$(python3 - "$payload" <<'PY'
import json, sys
try:
    d = json.loads(sys.argv[1])
    print(str(d.get("defaultUser") or "").strip())
except Exception:
    print("")
PY
    )"
  fi
  [[ -z "$target_user" ]] && target_user="${USER:-}"
  user_home=""
  if [[ -n "$target_user" ]]; then
    user_home="$(getent passwd "$target_user" 2>/dev/null | cut -d: -f6 || true)"
  fi
  [[ -z "$user_home" ]] && user_home="${HOME:-}"
  avatar_src=""
  for cand in \
    "${user_home:+$user_home/.face}" \
    "${user_home:+$user_home/.face.icon}" \
    "${target_user:+/var/lib/AccountsService/icons/$target_user}"; do
    if [[ -n "$cand" && -f "$cand" && -r "$cand" ]]; then
      avatar_src="$cand"
      break
    fi
  done
  avatar_dst=""
  if [[ -n "$avatar_src" ]]; then
    avatar_dst="$state_dir/avatar.img"
    same_a=0
    if [[ -f "$avatar_dst" ]] && command -v cmp >/dev/null 2>&1 && cmp -s -- "$avatar_src" "$avatar_dst"; then
      same_a=1
    fi
    if (( ! same_a )); then
      tmp_w="$(mktemp "$state_dir/.avatar.XXXXXX")"
      cp -- "$avatar_src" "$tmp_w"
      chmod 644 -- "$tmp_w"
      mv -f -- "$tmp_w" "$avatar_dst"
      tmp_w=""
    fi
  else
    rm -f -- "$state_dir/avatar.img" 2>/dev/null || true
  fi

  tmp_j="$(mktemp "$state_dir/.theme.XXXXXX")"
  if command -v python3 >/dev/null 2>&1; then
    python3 - "$payload" "$wall_dst" "$avatar_dst" >"$tmp_j" <<'PY'
import json, re, sys
raw, wall, avatar = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    obj = json.loads(raw)
    if not isinstance(obj, dict):
        obj = {}
except Exception:
    sys.stdout.write(raw + "\n")
    sys.exit(0)
if wall:
    obj["wallpaperPath"] = wall
else:
    obj.pop("wallpaperPath", None)
if avatar:
    obj["avatarPath"] = avatar
else:
    obj.pop("avatarPath", None)
ds = str(obj.get("defaultSession") or "").strip()
if ds and not ds.startswith("-") and re.fullmatch(r"[A-Za-z0-9_./ -]+", ds):
    obj["defaultSession"] = ds
else:
    obj.pop("defaultSession", None)
json.dump(obj, sys.stdout, indent=2)
sys.stdout.write("\n")
PY
  else
    printf '%s\n' "$payload" >"$tmp_j"
  fi

  chmod 644 -- "$tmp_j"
  mv -f -- "$tmp_j" "$state_dir/theme.json"
  tmp_j=""
  rm -f -- "$state_dir/monitors.conf" 2>/dev/null || true
fi

# Sync greetd [initial_session] auto-login when /etc/greetd/config.toml is managed by abricos-shell.
if [[ -f "$greetd_toml" ]] && grep -q "Managed by abricos-shell" "$greetd_toml" 2>/dev/null; then
  auto_on="0"
  def_user=""
  def_session=""
  if command -v python3 >/dev/null 2>&1; then
    {
      IFS= read -r auto_on || true
      IFS= read -r def_user || true
      IFS= read -r def_session || true
    } < <(python3 - "$payload" <<'PY'
import json, sys
try:
    d = json.loads(sys.argv[1])
    if not isinstance(d, dict):
        d = {}
except Exception:
    d = {}
print("1" if d.get("autoLogin") else "0")
print(str(d.get("defaultUser") or "").strip())
print(str(d.get("defaultSession") or "").strip())
PY
    ) || true
  fi

  session_exec=""
  session_re='^[A-Za-z0-9_./ -]+$'
  if [[ -n "$def_session" && "$def_session" =~ $session_re && "$def_session" != -* ]]; then
    case "${def_session,,}" in
      wayfire) session_exec="wayfire" ;;
      mango_stacking|mango-stacking|"mango stacking") session_exec="mango_stacking" ;;
      mango|mangowm) session_exec="mango" ;;
      *) session_exec="$def_session" ;;
    esac
  fi
  if [[ -n "$session_exec" ]]; then
    local_bin="${session_exec%% *}"
    if ! command -v -- "$local_bin" >/dev/null 2>&1; then
      if [[ "${local_bin,,}" == "mango_stacking" ]] && command -v mango >/dev/null 2>&1; then
        session_exec="mango"
      elif [[ "${local_bin,,}" == "mango_stacking" ]] && command -v wayfire >/dev/null 2>&1; then
        session_exec="wayfire"
      elif [[ "${local_bin,,}" == "wayfire" ]] && command -v mango_stacking >/dev/null 2>&1; then
        session_exec="mango_stacking"
      elif [[ "${local_bin,,}" == "wayfire" ]] && command -v mango >/dev/null 2>&1; then
        session_exec="mango"
      elif [[ "${local_bin,,}" == "mango" ]] && command -v mango_stacking >/dev/null 2>&1; then
        session_exec="mango_stacking"
      elif [[ "${local_bin,,}" == "mango" ]] && command -v wayfire >/dev/null 2>&1; then
        session_exec="wayfire"
      elif [[ -z "${ABRICOS_GREETD_TOML:-}" ]]; then
        if command -v mango_stacking >/dev/null 2>&1; then
          session_exec="mango_stacking"
        elif command -v wayfire >/dev/null 2>&1; then
          session_exec="wayfire"
        elif command -v mango >/dev/null 2>&1; then
          session_exec="mango"
        fi
      fi
    fi
  fi
  if [[ -z "$session_exec" ]]; then
    if command -v mango_stacking >/dev/null 2>&1; then
      session_exec="mango_stacking"
    elif command -v wayfire >/dev/null 2>&1; then
      session_exec="wayfire"
    elif command -v mango >/dev/null 2>&1; then
      session_exec="mango"
    else
      session_exec="mango_stacking"
    fi
  fi

  valid_user=0
  if [[ -n "$def_user" && "$def_user" =~ ^[A-Za-z_][A-Za-z0-9_.-]*[$]?$ ]]; then
    if [[ -n "${ABRICOS_GREETD_TOML:-}" ]] || id -u "$def_user" >/dev/null 2>&1; then
      valid_user=1
    fi
  fi

  tmp_g="$(mktemp)"
  {
    printf '# Managed by abricos-shell (Abricos Login Manager)\n'
    printf '[terminal]\nvt = 1\n\n'
    if [[ "$auto_on" == "1" ]] && (( valid_user )); then
      printf '[initial_session]\n'
      printf 'command = "/usr/share/abricos-greeter/launch-session.sh --autologin %s"\n' "$session_exec"
      printf 'user = "%s"\n\n' "$def_user"
    fi
    printf '[default_session]\n'
    printf 'command = "/usr/share/abricos-greeter/launch.sh"\n'
    printf 'user = "greeter"\n'
  } >"$tmp_g"
  chmod 644 "$tmp_g"

  if ! (command -v cmp >/dev/null 2>&1 && cmp -s "$tmp_g" "$greetd_toml"); then
    if [[ -w "$greetd_toml" ]]; then
      cat "$tmp_g" >"$greetd_toml"
      if [[ "$auto_on" == "1" ]] && (( valid_user )); then
        printf 'Auto-login enabled for %s on next boot.\n' "$def_user"
      else
        printf 'Login screen enabled on next boot.\n'
      fi
    elif (( apply_autologin )) && command -v pkexec >/dev/null 2>&1 && pkexec install -m 644 -o "$(id -un)" -g root "$tmp_g" "$greetd_toml" >/dev/null 2>&1; then
      if [[ "$auto_on" == "1" ]] && (( valid_user )); then
        printf 'Auto-login enabled for %s on next boot.\n' "$def_user"
      else
        printf 'Login screen enabled on next boot.\n'
      fi
    elif (( apply_autologin )); then
      printf "Permission denied on /etc/greetd/config.toml — run 'abricos greeter' once in terminal to enable auto-login.\n"
    fi
  elif (( apply_autologin )); then
    if [[ "$auto_on" == "1" && "$valid_user" != "1" ]]; then
      printf 'Enter a valid system username for Default user to enable auto-login.\n'
    elif [[ "$auto_on" == "1" ]]; then
      printf 'Auto-login active for %s on next boot.\n' "$def_user"
    else
      printf 'Login screen active (auto-login off).\n'
    fi
  fi
  rm -f "$tmp_g"
  tmp_g=""
elif (( apply_autologin )); then
  printf "Auto-login requires Abricos Login Manager (run 'abricos greeter' in terminal first).\n"
fi

if (( ! state_ok )); then
  (( strict )) && exit 2
  exit 0
fi
