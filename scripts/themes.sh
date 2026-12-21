#!/usr/bin/env bash
# Reads and writes JSON theme files under <shell>/themes/.
# Usage:
#   themes.sh list <themes_dir>
#   themes.sh save <themes_dir> <slug> <json>

set -euo pipefail

mode="${1:-}"
themes_dir="${2:-}"
[[ -n "$themes_dir" ]] || { echo "Usage: $0 list <dir> | save <dir> <slug> <json>" >&2; exit 2; }

case "$mode" in
  list)
    [[ -d "$themes_dir" ]] || exit 0
    shopt -s nullglob
    for f in "$themes_dir"/*.json; do
      [[ -f "$f" ]] || continue
      printf '<<<THEME:%s>>>\n' "$(basename "$f")"
      cat "$f"
      printf '\n'
    done
    ;;
  save)
    slug="${3:-}"
    payload="${4:-}"
    if [[ ! "$slug" =~ ^[a-z0-9][a-z0-9_-]{0,63}$ ]]; then
      echo "Invalid theme filename: $slug" >&2
      exit 2
    fi
    [[ -n "$payload" ]] || { echo "Empty theme payload" >&2; exit 2; }
    mkdir -p -- "$themes_dir"
    tmp="$(mktemp "$themes_dir/.theme.XXXXXX")"
    trap 'rm -f -- "$tmp"' EXIT
    printf '%s\n' "$payload" >"$tmp"
    chmod 644 -- "$tmp"
    mv -f -- "$tmp" "$themes_dir/$slug.json"
    ;;
  *)
    echo "Usage: $0 list <dir> | save <dir> <slug> <json>" >&2
    exit 2
    ;;
esac
