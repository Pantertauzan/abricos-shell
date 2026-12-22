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

if [ "$kind" = "image" ] || [ "$kind" = "image-fallback" ]; then
  head -c 25165825 > "$tmp" || true
  cat >/dev/null 2>&1 || true
  [ -s "$tmp" ] || exit 0
  bytes="$(wc -c < "$tmp" | tr -d ' ')"
  [ "$bytes" -le 25165824 ] || exit 0

  # When image/png is also offered on the clipboard, let the dedicated image/png watcher handle it
  # so browsers/apps don't create duplicates or deliver huge BMPs / unsupported formats.
  if [ "$kind" = "image-fallback" ]; then
    if wl-paste --list-types 2>/dev/null | grep -qx 'image/png'; then
      exit 0
    fi
  fi

  hex="$(od -An -tx1 -N12 "$tmp" 2>/dev/null | tr 'A-F' 'a-f' | tr -s ' \n' ' ' | sed 's/^ //')"
  mime="" ext=""
  case "$hex" in
    "89 50 4e 47"*) mime="image/png"; ext="png" ;;
    "ff d8 ff"*)    mime="image/jpeg"; ext="jpg" ;;
    "47 49 46 38"*) mime="image/gif"; ext="gif" ;;
    "42 4d"*)       mime="image/bmp"; ext="bmp" ;;
    "52 49 46 46"*"57 45 42 50"*) mime="image/webp"; ext="webp" ;;
    "49 49 2a 00"*|"4d 4d 00 2a"*) mime="image/tiff"; ext="tif" ;;
    "3c 73 76 67"*|"3c 3f 78 6d 6c"*) mime="image/svg+xml"; ext="svg" ;;
    *) exit 0 ;;
  esac

  # Convert WebP/TIFF to PNG when a converter is installed so Qt6 renders thumbnails without qt6-imageformats.
  if [ "$mime" = "image/webp" ] || [ "$mime" = "image/tiff" ]; then
    conv="$dir/.conv-$id.png"
    converted=0
    if [ "$mime" = "image/webp" ] && command -v dwebp >/dev/null 2>&1; then
      dwebp -quiet "$tmp" -o "$conv" 2>/dev/null && converted=1 || true
    elif command -v magick >/dev/null 2>&1; then
      magick "$tmp" "png:$conv" 2>/dev/null && converted=1 || true
    elif command -v convert >/dev/null 2>&1; then
      convert "$tmp" "png:$conv" 2>/dev/null && converted=1 || true
    elif command -v ffmpeg >/dev/null 2>&1; then
      ffmpeg -y -loglevel error -i "$tmp" -frames:v 1 "$conv" 2>/dev/null && converted=1 || true
    fi
    if [ "$converted" -eq 1 ] && [ -s "$conv" ]; then
      mv -f -- "$conv" "$tmp"
      mime="image/png"
      ext="png"
      bytes="$(wc -c < "$tmp" | tr -d ' ')"
    else
      rm -f -- "$conv"
    fi
  fi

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
