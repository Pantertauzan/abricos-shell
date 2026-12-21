#!/bin/sh
# Hook invoked by `wl-paste --type text|image --watch sh capture.sh <kind> <ram_dir>`.
set -eu

kind="${1:-text}"
dir="${2:-}"
[ -n "$dir" ] || exit 0

case "${CLIPBOARD_STATE:-}" in
  sensitive|nil|clear) exit 0 ;;
esac

mkdir -p -m 700 "$dir"
id="$(date +%s%N 2>/dev/null || date +%s)-$$"
tmp="$dir/.tmp-$kind-$id"
dest=""
trap 'rm -f -- "$tmp" ${dest:+"$dest"}' EXIT

if [ "$kind" = "image" ]; then
  head -c 8388609 > "$tmp" || true
  [ -s "$tmp" ] || exit 0
  bytes="$(wc -c < "$tmp" | tr -d ' ')"
  [ "$bytes" -le 8388608 ] || exit 0

  hex="$(od -An -tx1 -N12 "$tmp" 2>/dev/null | tr -s ' \n' ' ' | sed 's/^ //')"
  mime="" ext=""
  case "$hex" in
    "89 50 4e 47"*) mime="image/png"; ext="png" ;;
    "ff d8 ff"*)    mime="image/jpeg"; ext="jpg" ;;
    "47 49 46 38"*) mime="image/gif"; ext="gif" ;;
    "42 4d"*)       mime="image/bmp"; ext="bmp" ;;
    "52 49 46 46"*"57 45 42 50"*) mime="image/webp"; ext="webp" ;;
    *) exit 0 ;;
  esac

  hash="$(sha256sum "$tmp" | awk '{print $1}')"
  dest="$dir/i-$id.$ext"
  mv -- "$tmp" "$dest"
  MIME="$mime" DEST="$dest" HASH="$hash" BYTES="$bytes" awk 'BEGIN {
    p = ENVIRON["DEST"]; gsub(/\\/, "&&", p); gsub(/"/, "\\\"", p);
    printf "{\"kind\":\"image\",\"mime\":\"%s\",\"path\":\"%s\",\"hash\":\"%s\",\"bytes\":%s}\n",
      ENVIRON["MIME"], p, ENVIRON["HASH"], ENVIRON["BYTES"];
  }'
  trap - EXIT
  exit 0
fi

head -c 262145 > "$tmp" || true
[ -s "$tmp" ] || exit 0
bytes="$(wc -c < "$tmp" | tr -d ' ')"
[ "$bytes" -le 262144 ] || exit 0
grep -q '[^[:space:]]' "$tmp" || exit 0

hash="$(sha256sum "$tmp" | awk '{print $1}')"
dest="$dir/t-$id.txt"
mv -- "$tmp" "$dest"

DEST="$dest" HASH="$hash" BYTES="$bytes" awk '
function jesc(s) {
  gsub(/\\/, "&&", s);
  gsub(/"/, "\\\"", s);
  gsub(/\t/, " ", s);
  gsub(/\r/, "", s);
  gsub(/[\001-\037\177]/, " ", s);
  return s;
}
{
  lines++;
  if (length(prev) < 260) {
    line = length($0) > 320 ? substr($0, 1, 320) : $0;
    gsub(/^[[:space:]]+|[[:space:]]+$/, "", line);
    if (line != "") prev = (prev == "" ? line : prev " " line);
  }
}
END {
  if (lines == 0) lines = 1;
  if (length(prev) > 240) prev = substr(prev, 1, 240);
  printf "{\"kind\":\"text\",\"mime\":\"text/plain;charset=utf-8\",\"path\":\"%s\",\"hash\":\"%s\",\"bytes\":%s,\"lines\":%d,\"preview\":\"%s\"}\n",
    jesc(ENVIRON["DEST"]), ENVIRON["HASH"], ENVIRON["BYTES"], lines, jesc(prev);
}
' "$dest"
trap - EXIT
