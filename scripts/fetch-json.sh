#!/usr/bin/env bash
# Fetches a JSON URL using system curl with IPv4 fallback.
set -euo pipefail

url="${1:-}"
[[ -n "$url" ]] || { echo "Missing URL" >&2; exit 2; }

if ! command -v curl >/dev/null 2>&1; then
  echo "curl not installed" >&2
  exit 127
fi

curl_pid=""
tmp_out=""
cleanup() {
  if [[ -n "$curl_pid" ]]; then
    kill "$curl_pid" 2>/dev/null || true
    wait "$curl_pid" 2>/dev/null || true
  fi
  [[ -n "$tmp_out" ]] && rm -f -- "$tmp_out" 2>/dev/null || true
}
trap cleanup EXIT
trap 'cleanup; exit 143' INT TERM HUP

do_fetch() {
  local extra=("$@")
  local rc=0
  tmp_out="$(mktemp "${XDG_RUNTIME_DIR:-/tmp}/abricos-fetch.XXXXXX")"
  curl -sS -L --proto '=https,http' --proto-redir '=https,http' \
    --connect-timeout 8 --max-time 15 \
    -A "abricos-shell/1.0" -H "Accept: application/json" \
    "${extra[@]}" -w $'\n%{http_code}' -- "$url" >"$tmp_out" 2>/dev/null &
  curl_pid=$!
  wait "$curl_pid" || rc=$?
  curl_pid=""
  if (( rc != 0 )); then
    rm -f -- "$tmp_out" 2>/dev/null || true
    tmp_out=""
    return "$rc"
  fi
  local out
  out="$(cat "$tmp_out")"
  rm -f -- "$tmp_out" 2>/dev/null || true
  tmp_out=""
  local code="${out##*$'\n'}"
  local body="${out%$'\n'*}"
  if [[ "$code" =~ ^2[0-9][0-9]$ ]]; then
    printf '%s' "$body"
    return 0
  fi
  echo "HTTP ${code:-error}" >&2
  return 200
}

rc=0
do_fetch || rc=$?
(( rc == 0 )) && exit 0

if (( rc != 200 )); then
  rc2=0
  do_fetch -4 || rc2=$?
  (( rc2 == 0 )) && exit 0
  rc="$rc2"
fi

case "$rc" in
  200) exit 1 ;;
  28)  echo "Request timed out" >&2 ;;
  35|51|58|60|77|83) echo "TLS/HTTPS error" >&2 ;;
  *)   echo "Network unavailable" >&2 ;;
esac
exit 1
