#!/usr/bin/env bash
# Connects to a saved, open, new, or hidden Wi-Fi network across NetworkManager (nmcli),
# iwd (iwctl), wpa_supplicant (wpa_cli), or ConnMan (connmanctl).
#
# Password is passed via ABRICOS_WIFI_PASS env var (fallback: QUICKY_WIFI_PASS, never on CLI args).
# Usage:
#   ABRICOS_WIFI_PASS="..." bash scripts/wifi-connect.sh <nm|iwd|wpa|connman> <dev> <ssid> [hidden_0_or_1] [secure_0_or_1] [wpa_ctrl_dir]
#
# Exit codes:
#   0 = connected
#   3 = password required (UI should prompt the user for a password)
#   1 = connection failed (concise reason printed to stderr)

set -uo pipefail

backend="${1:-}"
dev="${2:-}"
ssid="${3:-}"
hidden="${4:-0}"
secure="${5:-1}"
wpa_ctrl_dir="${6:-}"
pass="${ABRICOS_WIFI_PASS:-${QUICKY_WIFI_PASS:-}}"

[[ -n "$ssid" ]] || { echo "Enter a network name (SSID)." >&2; exit 1; }
[[ "$hidden" == "1" ]] || hidden=0
[[ "$secure" == "1" ]] || secure=0

run_to() {
  if command -v timeout >/dev/null 2>&1; then
    timeout 25 "$@"
  else
    "$@"
  fi
}

friendly_err() {
  local raw="$1"
  local low="${raw,,}"
  if [[ "$low" == *"secrets were required"* || "$low" == *"no secrets"* || "$low" == *"passphrase"* || "$low" == *"invalid-key"* || "$low" == *"pre-shared key"* || "$low" == *"psk"* ]]; then
    echo "Wrong password or authentication failed."
    return
  fi
  if [[ "$low" == *"no network with ssid"* || "$low" == *"not found"* || "$low" == *"cannot find"* ]]; then
    echo "Network '$ssid' not found (if hidden, turn on Hidden network)."
    return
  fi
  if [[ "$low" == *"timeout"* || "$low" == *"timed out"* ]]; then
    echo "Connection timed out — check signal or password."
    return
  fi
  local line
  line="$(printf '%s\n' "$raw" | sed 's/^Error:[[:space:]]*//' | awk 'NF { print; exit }')"
  echo "${line:-Failed to connect to '$ssid'.}"
}

case "$backend" in
  nm)
    command -v nmcli >/dev/null 2>&1 || { echo "nmcli not found." >&2; exit 1; }

    saved_uuid=""
    while IFS= read -r line; do
      uuid="${line%%:*}"
      rest="${line#*:}"
      ctype="${rest%%:*}"
      cname="${rest#*:}"
      cname="${cname//\\:/:}"
      if [[ "$ctype" == "802-11-wireless" && "$cname" == "$ssid" ]]; then
        saved_uuid="$uuid"
        break
      fi
    done < <(nmcli -t -f UUID,TYPE,NAME connection show 2>/dev/null || true)

    if [[ -z "$pass" ]]; then
      if [[ -n "$saved_uuid" && "$hidden" == "0" ]]; then
        out="$(run_to nmcli connection up uuid "$saved_uuid" 2>&1)" && exit 0
        low="${out,,}"
        if [[ "$low" == *"secrets were required"* || "$low" == *"no secrets"* || "$low" == *"802-11-wireless-security"* ]]; then
          echo "Password required" >&2
          exit 3
        fi
        friendly_err "$out" >&2
        exit 1
      fi
      if (( secure == 1 )); then
        echo "Password required" >&2
        exit 3
      fi
      args=(device wifi connect "$ssid")
      [[ -n "$dev" ]] && args+=(ifname "$dev")
      (( hidden == 1 )) && args+=(hidden yes)
      out="$(run_to nmcli "${args[@]}" 2>&1)" && exit 0
      low="${out,,}"
      if [[ "$low" == *"secrets were required"* || "$low" == *"no secrets"* ]]; then
        echo "Password required" >&2
        exit 3
      fi
      friendly_err "$out" >&2
      exit 1
    fi

    if [[ -n "$saved_uuid" ]]; then
      nmcli connection delete uuid "$saved_uuid" >/dev/null 2>&1 || true
    fi

    if (( hidden == 1 )); then
      args=(connection add type wifi con-name "$ssid" ssid "$ssid" wifi.hidden yes wifi-sec.key-mgmt wpa-psk wifi-sec.psk "$pass")
      [[ -n "$dev" ]] && args+=(ifname "$dev")
      out="$(run_to nmcli "${args[@]}" 2>&1)" || { friendly_err "$out" >&2; exit 1; }
      out="$(run_to nmcli connection up id "$ssid" 2>&1)" && exit 0
      nmcli connection delete id "$ssid" >/dev/null 2>&1 || true
      friendly_err "$out" >&2
      exit 1
    fi

    args=(device wifi connect "$ssid" password "$pass")
    [[ -n "$dev" ]] && args+=(ifname "$dev")
    out="$(run_to nmcli "${args[@]}" 2>&1)" && exit 0
    nmcli connection delete id "$ssid" >/dev/null 2>&1 || true
    friendly_err "$out" >&2
    exit 1
    ;;

  iwd)
    command -v iwctl >/dev/null 2>&1 || { echo "iwctl not found." >&2; exit 1; }
    [[ -n "$dev" ]] || { echo "No Wi-Fi device detected." >&2; exit 1; }

    is_known=0
    if iwctl known-networks list 2>/dev/null | sed -E $'s/\x1b\\[[0-9;]*[[:alpha:]]//g' | grep -Fqx "  $ssid" \
       || iwctl known-networks list 2>/dev/null | sed -E $'s/\x1b\\[[0-9;]*[[:alpha:]]//g' | awk -v s="$ssid" '{ sub(/^[[:space:]]+/, ""); if (index($0, s " ") == 1 || $0 == s) { found=1; exit } } END { exit !found }'; then
      is_known=1
    fi

    op="connect"
    (( hidden == 1 )) && op="connect-hidden"

    if [[ -z "$pass" ]]; then
      if (( ! is_known && secure == 1 )); then
        echo "Password required" >&2
        exit 3
      fi
      out="$(run_to iwctl station "$dev" "$op" "$ssid" </dev/null 2>&1)" && exit 0
      low="${out,,}"
      if [[ "$low" == *"passphrase"* || "$low" == *"operation failed"* ]]; then
        echo "Password required" >&2
        exit 3
      fi
      friendly_err "$out" >&2
      exit 1
    fi

    if (( is_known )); then
      iwctl known-networks "$ssid" forget </dev/null >/dev/null 2>&1 || true
    fi
    out="$(run_to iwctl --passphrase "$pass" station "$dev" "$op" "$ssid" </dev/null 2>&1)" && exit 0
    friendly_err "$out" >&2
    exit 1
    ;;

  wpa)
    command -v wpa_cli >/dev/null 2>&1 || { echo "wpa_cli not found." >&2; exit 1; }
    [[ -n "$dev" ]] || { echo "No Wi-Fi device detected." >&2; exit 1; }

    if [[ -z "$wpa_ctrl_dir" ]]; then
      for cand in /run/wpa_supplicant /var/run/wpa_supplicant; do
        if [[ -d "$cand" ]]; then
          wpa_ctrl_dir="$cand"
          break
        fi
      done
    fi

    wpa_args=(-i "$dev")
    [[ -n "$wpa_ctrl_dir" ]] && wpa_args=(-p "$wpa_ctrl_dir" -i "$dev")

    existing_id="$(wpa_cli "${wpa_args[@]}" list_networks 2>/dev/null | awk -F '\t' -v s="$ssid" 'NR>1 && $2==s { print $1; exit }')"
    if [[ -z "$pass" ]]; then
      if [[ -n "$existing_id" ]]; then
        wpa_cli "${wpa_args[@]}" select_network "$existing_id" >/dev/null 2>&1 && exit 0
      fi
      if (( secure == 1 )); then
        echo "Password required" >&2
        exit 3
      fi
    fi

    net_id="$existing_id"
    if [[ -z "$net_id" ]]; then
      net_id="$(wpa_cli "${wpa_args[@]}" add_network 2>/dev/null | tail -n1 | tr -d '\r\n')"
    fi
    [[ "$net_id" =~ ^[0-9]+$ ]] || { echo "Could not add wpa_supplicant network." >&2; exit 1; }

    wpa_cli "${wpa_args[@]}" set_network "$net_id" ssid "\"$ssid\"" >/dev/null 2>&1 || { echo "Failed to set SSID." >&2; exit 1; }
    if [[ -n "$pass" ]]; then
      wpa_cli "${wpa_args[@]}" set_network "$net_id" psk "\"$pass\"" >/dev/null 2>&1 || {
        wpa_cli "${wpa_args[@]}" remove_network "$net_id" >/dev/null 2>&1 || true
        echo "Invalid Wi-Fi password (WPA passphrase must be 8-63 characters)." >&2
        exit 1
      }
    else
      wpa_cli "${wpa_args[@]}" set_network "$net_id" key_mgmt NONE >/dev/null 2>&1 || true
    fi
    (( hidden == 1 )) && wpa_cli "${wpa_args[@]}" set_network "$net_id" scan_ssid 1 >/dev/null 2>&1 || true
    wpa_cli "${wpa_args[@]}" enable_network "$net_id" >/dev/null 2>&1 || true
    wpa_cli "${wpa_args[@]}" select_network "$net_id" >/dev/null 2>&1 || { echo "Failed to select network." >&2; exit 1; }
    wpa_cli "${wpa_args[@]}" save_config >/dev/null 2>&1 || true
    exit 0
    ;;

  connman)
    command -v connmanctl >/dev/null 2>&1 || { echo "connmanctl not found." >&2; exit 1; }
    svc_id="$(connmanctl services 2>/dev/null | awk -v s="$ssid" '
      {
        line = $0
        sub(/^[*AO[:space:]]+/, "", line)
        n = split(line, parts, /[[:space:]]+/)
        if (n >= 2) {
          svc = parts[n]
          name = line
          sub(/[[:space:]]+[^[:space:]]+$/, "", name)
          if (name == s && svc ~ /^wifi_/) { print svc; exit }
        }
      }')"
    [[ -n "$svc_id" ]] || { echo "Network '$ssid' not found via ConnMan." >&2; exit 1; }

    if [[ -z "$pass" ]]; then
      if (( secure == 1 )); then
        out="$(run_to connmanctl connect "$svc_id" </dev/null 2>&1)" && exit 0
        low="${out,,}"
        if [[ "$low" == *"passphrase"* || "$low" == *"agent"* || "$low" == *"input"* || "$low" == *"failed"* ]]; then
          echo "Password required" >&2
          exit 3
        fi
        friendly_err "$out" >&2
        exit 1
      fi
      out="$(run_to connmanctl connect "$svc_id" </dev/null 2>&1)" && exit 0
      friendly_err "$out" >&2
      exit 1
    fi

    out="$( {
      printf 'agent on\n'
      printf 'connect %s\n' "$svc_id"
      sleep 1
      printf '%s\n' "$pass"
      sleep 5
      printf 'quit\n'
    } | run_to connmanctl 2>&1 )" || true
    if connmanctl services "$svc_id" 2>/dev/null | grep -Eq 'State = (ready|online)'; then
      exit 0
    fi
    friendly_err "$out" >&2
    exit 1
    ;;

  *)
    echo "No active Wi-Fi daemon detected." >&2
    exit 1
    ;;
esac
