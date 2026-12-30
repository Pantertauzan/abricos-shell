#!/usr/bin/env bash
# Discovers installed Wayland desktop sessions and login users for Abricos Greeter.
# Emits one JSON object on stdout: {"sessions":[...],"users":[...]}.

set -euo pipefail

json_escape() {
  local s="$1"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  s="${s//$'\t'/\\t}"
  s="${s//$'\n'/}"
  s="${s//$'\r'/}"
  # Strip any remaining ASCII control chars (0x00-0x1F) so JSON stays valid.
  s="$(printf '%s' "$s" | LC_ALL=C tr -d '\000-\037')"
  printf '%s' "$s"
}

# Parse .desktop session files in /usr/share/wayland-sessions and /usr/local/share/wayland-sessions.
declare -a mango_stacking_json=()
declare -a wayfire_json=()
declare -a mango_json=()
declare -a other_json=()
declare -a sess_json=()
declare -A seen_sess=()
has_mango_stacking=0
has_wayfire=0
has_mango=0

scan_dir() {
  local dir="$1" stype="$2"
  [[ -d "$dir" ]] || return 0
  local f
  for f in "$dir"/*.desktop; do
    [[ -r "$f" ]] || continue
    local in_entry=0 name="" exec_cmd="" desktop_names="" hidden="" nodisp="" try_exec=""
    while IFS= read -r line || [[ -n "$line" ]]; do
      line="${line%$'\r'}"
      if [[ "$line" == "[Desktop Entry]" ]]; then
        in_entry=1; continue
      elif [[ "$line" == \[*\] ]]; then
        (( in_entry )) && break
        continue
      fi
      (( in_entry )) || continue
      case "$line" in
        Name=*)         [[ -z "$name" ]] && name="${line#Name=}" ;;
        Exec=*)         [[ -z "$exec_cmd" ]] && exec_cmd="${line#Exec=}" ;;
        TryExec=*)      [[ -z "$try_exec" ]] && try_exec="${line#TryExec=}" ;;
        DesktopNames=*) [[ -z "$desktop_names" ]] && desktop_names="${line#DesktopNames=}" ;;
        Hidden=*)       hidden="${line#Hidden=}" ;;
        NoDisplay=*)    nodisp="${line#NoDisplay=}" ;;
      esac
    done < "$f"

    [[ "${hidden,,}" == "true" || "${nodisp,,}" == "true" ]] && continue
    [[ -n "$name" && -n "$exec_cmd" ]] || continue
    if [[ -n "$try_exec" ]] && ! command -v "$try_exec" >/dev/null 2>&1 && [[ ! -x "$try_exec" ]]; then
      continue
    fi

    # Strip freedesktop Exec field codes (%f, %F, %u, %U, etc.).
    exec_cmd="$(printf '%s' "$exec_cmd" | sed -E 's/[[:space:]]+%[a-zA-Z]//g')"
    local id
    id="$(basename "$f" .desktop)"
    local key="${stype}:${id}"
    [[ -n "${seen_sess[$key]+x}" ]] && continue
    seen_sess["$key"]=1

    local dname="${desktop_names%%;*}"
    [[ -z "$dname" ]] && dname="$id"
    local dnames="${desktop_names//;/:}"
    while [[ "$dnames" == :* ]]; do dnames="${dnames#:}"; done
    while [[ "$dnames" == *: ]]; do dnames="${dnames%:}"; done
    [[ -z "$dnames" ]] && dnames="$dname"

    local item
    printf -v item '{"id":"%s","name":"%s","exec":"%s","type":"%s","desktop":"%s","desktopNames":"%s"}' \
      "$(json_escape "$id")" \
      "$(json_escape "$name")" \
      "$(json_escape "$exec_cmd")" \
      "$(json_escape "$stype")" \
      "$(json_escape "$dname")" \
      "$(json_escape "$dnames")"
    # Keep Mango Stacking, Wayfire, and MangoWM sessions ordered cleanly at the front.
    local low_id="${id,,}" low_name="${name,,}" low_exec="${exec_cmd,,}"
    if [[ "$low_id" == *mango_stacking* || "$low_id" == *mango-stacking* || "$low_name" == *"mango stacking"* || "$low_exec" == *mango_stacking* ]]; then
      has_mango_stacking=1
      mango_stacking_json+=("$item")
    elif [[ "$low_id" == *wayfire* || "$low_name" == *wayfire* || "$low_exec" == *wayfire* ]]; then
      has_wayfire=1
      wayfire_json+=("$item")
    elif [[ "$low_id" == *mango* || "$low_name" == *mango* || "$low_exec" == *mango* ]]; then
      has_mango=1
      mango_json+=("$item")
    else
      other_json+=("$item")
    fi
  done
}

scan_dir "/usr/share/wayland-sessions" "wayland"
scan_dir "/usr/local/share/wayland-sessions" "wayland"

# Synthesize fallback entries when Mango Stacking, Wayfire, or MangoWM is installed without a .desktop file.
if (( ! has_mango_stacking )) && command -v mango_stacking >/dev/null 2>&1; then
  mango_stacking_json+=('{"id":"mango_stacking","name":"Mango Stacking","exec":"mango_stacking","type":"wayland","desktop":"mango_stacking","desktopNames":"mango:wlroots"}')
  has_mango_stacking=1
fi
if (( ! has_wayfire )) && command -v wayfire >/dev/null 2>&1; then
  wayfire_json+=('{"id":"wayfire","name":"Wayfire","exec":"wayfire","type":"wayland","desktop":"wayfire","desktopNames":"wayfire:wlroots"}')
  has_wayfire=1
fi
if (( ! has_mango )) && command -v mango >/dev/null 2>&1; then
  mango_json+=('{"id":"mango","name":"MangoWM","exec":"mango","type":"wayland","desktop":"mango","desktopNames":"mango:wlroots"}')
  has_mango=1
fi

sess_json=(
  "${mango_stacking_json[@]+"${mango_stacking_json[@]}"}"
  "${wayfire_json[@]+"${wayfire_json[@]}"}"
  "${mango_json[@]+"${mango_json[@]}"}"
  "${other_json[@]+"${other_json[@]}"}"
)

# Keep a safe fallback entry if no sessions or compositors were discovered.
if [[ ${#sess_json[@]} -eq 0 ]]; then
  sess_json+=('{"id":"mango_stacking","name":"Mango Stacking","exec":"mango_stacking","type":"wayland","desktop":"mango_stacking","desktopNames":"mango:wlroots"}')
fi

# Discover human login accounts (UID 1000..65533 with an interactive login shell).
declare -a user_json=()
declare -A seen_user=()
_passwd_stream() {
  if command -v getent >/dev/null 2>&1; then
    getent passwd 2>/dev/null || cat /etc/passwd 2>/dev/null || true
  else
    cat /etc/passwd 2>/dev/null || true
  fi
}
while IFS=: read -r uname _ uid _ gecos uhome shell; do
  [[ "$uid" =~ ^[0-9]+$ ]] || continue
  (( uid >= 1000 && uid < 65534 )) || continue
  [[ -n "${seen_user[$uname]+x}" ]] && continue
  case "$shell" in
    */nologin|*/false|""|/bin/sync|/sbin/shutdown|/sbin/halt) continue ;;
  esac
  seen_user["$uname"]=1
  display="${gecos%%,*}"
  [[ -z "$display" ]] && display="$uname"
  avatar=""
  for cand in \
    "/var/lib/AccountsService/icons/$uname" \
    "${uhome:+$uhome/.face}" \
    "${uhome:+$uhome/.face.icon}"; do
    if [[ -n "$cand" && -f "$cand" && -r "$cand" ]]; then
      avatar="$cand"
      break
    fi
  done
  local_item=""
  printf -v local_item '{"username":"%s","display":"%s","avatar":"%s"}' \
    "$(json_escape "$uname")" "$(json_escape "$display")" "$(json_escape "$avatar")"
  user_json+=("$local_item")
done < <(_passwd_stream)

# Surface a fresh (<20s old) session launch failure on return to the greeter.
last_err=""
err_file="${ABRICOS_GREETER_STATE:-/var/lib/abricos-greeter}/last-error"
if [[ -r "$err_file" ]]; then
  err_ts="" err_msg=""
  {
    IFS= read -r err_ts || true
    IFS= read -r err_msg || true
  } < "$err_file"
  if [[ "$err_ts" =~ ^[0-9]+$ && -n "$err_msg" ]]; then
    now_ts="$(date +%s)"
    age=$(( now_ts - err_ts ))
    if (( age >= 0 && age <= 20 )); then
      last_err="$err_msg"
    fi
  fi
fi

printf '{"sessions":['
for i in "${!sess_json[@]}"; do
  (( i > 0 )) && printf ','
  printf '%s' "${sess_json[$i]}"
done
printf '],"users":['
for i in "${!user_json[@]}"; do
  (( i > 0 )) && printf ','
  printf '%s' "${user_json[$i]}"
done
printf '],"lastError":"%s"}\n' "$(json_escape "$last_err")"
