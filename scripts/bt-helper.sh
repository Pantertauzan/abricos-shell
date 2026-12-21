#!/usr/bin/env bash
# Bluetooth daemon detection, rfkill unblock, pairing agent, and audio-profile helper for Abricos Shell.
# Usage:
#   bt-helper.sh detect
#   bt-helper.sh unblock
#   bt-helper.sh power <on|off>
#   bt-helper.sh connect <MAC>
#   bt-helper.sh disconnect <MAC>
#   bt-helper.sh forget <MAC>
#   bt-helper.sh scan-off

set -euo pipefail

action="${1:-}"
arg2="${2:-}"

valid_mac() {
  [[ "$1" =~ ^[0-9A-Fa-f]{2}(:[0-9A-Fa-f]{2}){5}$ ]]
}

run_btctl() {
  if command -v timeout >/dev/null 2>&1; then
    timeout "$1" bluetoothctl
  else
    bluetoothctl
  fi
}

detect_bluetooth() {
  local daemon_bin="" unit_path="" cli_bin="" service_active=0 service_enabled=0
  local rfkill_soft=0 rfkill_hard=0 cand line

  for cand in \
    /usr/lib/bluetooth/bluetoothd \
    /usr/libexec/bluetooth/bluetoothd \
    /usr/sbin/bluetoothd \
    /usr/bin/bluetoothd; do
    if [[ -x "$cand" ]]; then
      daemon_bin="$cand"
      break
    fi
  done

  if [[ -z "$daemon_bin" ]] && command -v bluetoothd >/dev/null 2>&1; then
    daemon_bin="$(command -v bluetoothd)"
  fi

  if [[ -d /run/systemd/system ]] && command -v systemctl >/dev/null 2>&1; then
    unit_path="$(systemctl show -p FragmentPath --value bluetooth.service 2>/dev/null || true)"
    if [[ -z "$daemon_bin" ]]; then
      local exec_raw=""
      exec_raw="$(systemctl show -p ExecStart --value bluetooth.service 2>/dev/null || true)"
      if [[ "$exec_raw" =~ path=([^[:space:];]+) ]]; then
        daemon_bin="${BASH_REMATCH[1]}"
      fi
    fi
    systemctl is-active --quiet bluetooth.service 2>/dev/null && service_active=1
    systemctl is-enabled --quiet bluetooth.service 2>/dev/null && service_enabled=1
  fi

  if (( ! service_active )) && command -v pgrep >/dev/null 2>&1; then
    pgrep -x bluetoothd >/dev/null 2>&1 && service_active=1
  fi
  if (( ! service_active )) && command -v busctl >/dev/null 2>&1; then
    busctl status org.bluez >/dev/null 2>&1 && service_active=1
  fi

  if command -v bluetoothctl >/dev/null 2>&1; then
    cli_bin="$(command -v bluetoothctl)"
  fi

  if command -v rfkill >/dev/null 2>&1; then
    while IFS= read -r line; do
      [[ -z "$line" ]] && continue
      [[ "$line" == *blocked* ]] || continue
      local s="" h=""
      read -r s h <<<"$line"
      [[ "$s" == "blocked" ]] && rfkill_soft=1
      [[ "$h" == "blocked" ]] && rfkill_hard=1
    done < <(rfkill -n -o SOFT,HARD list bluetooth 2>/dev/null || true)
  else
    local rdir rtype rsoft rhard
    for rdir in /sys/class/rfkill/rfkill*; do
      [[ -r "$rdir/type" ]] || continue
      read -r rtype <"$rdir/type" 2>/dev/null || continue
      [[ "$rtype" == "bluetooth" ]] || continue
      read -r rsoft <"$rdir/soft" 2>/dev/null || rsoft=0
      read -r rhard <"$rdir/hard" 2>/dev/null || rhard=0
      [[ "$rsoft" == "1" ]] && rfkill_soft=1
      [[ "$rhard" == "1" ]] && rfkill_hard=1
    done
  fi

  printf 'daemon_bin=%s\n' "$daemon_bin"
  printf 'unit_path=%s\n' "$unit_path"
  printf 'cli_bin=%s\n' "$cli_bin"
  printf 'service_active=%d\n' "$service_active"
  printf 'service_enabled=%d\n' "$service_enabled"
  printf 'rfkill_soft=%d\n' "$rfkill_soft"
  printf 'rfkill_hard=%d\n' "$rfkill_hard"
}

if [[ "$action" == "detect" ]]; then
  detect_bluetooth
  exit 0
fi

if [[ "$action" == "unblock" ]]; then
  command -v rfkill >/dev/null 2>&1 && rfkill unblock bluetooth >/dev/null 2>&1 || true
  if command -v bluetoothctl >/dev/null 2>&1; then
    bluetoothctl power on >/dev/null 2>&1 || true
  fi
  exit 0
fi

if [[ "$action" == "power" ]]; then
  case "$arg2" in
    on)
      command -v rfkill >/dev/null 2>&1 && rfkill unblock bluetooth >/dev/null 2>&1 || true
      command -v bluetoothctl >/dev/null 2>&1 || exit 127
      bluetoothctl power on >/dev/null 2>&1
      ;;
    off)
      command -v bluetoothctl >/dev/null 2>&1 || exit 127
      bluetoothctl power off >/dev/null 2>&1
      ;;
    *)
      echo "Usage: $0 power {on|off}" >&2
      exit 2
      ;;
  esac
  exit 0
fi

command -v bluetoothctl >/dev/null 2>&1 || exit 127

mac="$arg2"

case "$action" in
  scan-off)
    bluetoothctl scan off >/dev/null 2>&1 || true
    ;;

  disconnect)
    valid_mac "$mac" || exit 2
    bluetoothctl disconnect "$mac" >/dev/null 2>&1 || true
    ;;

  forget)
    valid_mac "$mac" || exit 2
    bluetoothctl scan off >/dev/null 2>&1 || true
    bluetoothctl remove "$mac" >/dev/null 2>&1 || true
    ;;

  connect)
    valid_mac "$mac" || exit 2
    # Always stop active HCI inquiry scan first so L2CAP/SDP/A2DP negotiation does not time out.
    bluetoothctl scan off >/dev/null 2>&1 || true

    info_out="$(bluetoothctl info "$mac" 2>/dev/null || true)"
    is_paired=0
    grep -Eq '^[[:space:]]*Paired:[[:space:]]*yes' <<<"$info_out" && is_paired=1

    # Keep a single bluetoothctl session alive with a registered default NoInputNoOutput agent
    # so BlueZ authorizes incoming A2DP/HFP/AVRCP profile requests from headsets instead of dropping after 2-3s.
    if (( ! is_paired )); then
      {
        printf 'agent NoInputNoOutput\n'
        printf 'default-agent\n'
        printf 'scan off\n'
        printf 'pair %s\n' "$mac"
        sleep 4
        printf 'trust %s\n' "$mac"
        sleep 1
        printf 'connect %s\n' "$mac"
        sleep 3
        printf 'quit\n'
      } | run_btctl 22 >/dev/null 2>&1 || true
    else
      {
        printf 'agent NoInputNoOutput\n'
        printf 'default-agent\n'
        printf 'scan off\n'
        printf 'trust %s\n' "$mac"
        printf 'connect %s\n' "$mac"
        sleep 3
        printf 'quit\n'
      } | run_btctl 14 >/dev/null 2>&1 || true
    fi

    # Second-chance retry if SDP audio UUIDs finished registering right after pairing.
    after_info="$(bluetoothctl info "$mac" 2>/dev/null || true)"
    if ! grep -Eq '^[[:space:]]*Connected:[[:space:]]*yes' <<<"$after_info"; then
      sleep 1
      {
        printf 'agent NoInputNoOutput\n'
        printf 'default-agent\n'
        printf 'trust %s\n' "$mac"
        printf 'connect %s\n' "$mac"
        sleep 3
        printf 'quit\n'
      } | run_btctl 12 >/dev/null 2>&1 || true
    fi

    final_info="$(bluetoothctl info "$mac" 2>/dev/null || true)"
    grep -Eq '^[[:space:]]*Connected:[[:space:]]*yes' <<<"$final_info"
    ;;

  *)
    echo "Usage: $0 detect | unblock | power {on|off} | {connect|disconnect|forget} <MAC> | scan-off" >&2
    exit 2
    ;;
esac
