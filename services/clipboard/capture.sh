#!/bin/sh
# Hook invoked by a single `wl-paste --watch sh capture.sh <ram_dir>` watcher.
# Captures both text and images without concurrent watcher contention, drains stdin
# cleanly so the clipboard owner never sees SIGPIPE, and notifies ClipboardService
# when the selection becomes empty (`cleared`) or password-protected (`sensitive`).
set -eu

dir="${1:-}"
[ -n "$dir" ] || exit 0

case "${CLIPBOARD_STATE:-}" in
  sensitive)
    cat >/dev/null 2>&1 || true
    printf '{"kind":"sensitive"}\n'
    exit 0
    ;;
  nil|clear)
    cat >/dev/null 2>&1 || true
    printf '{"kind":"cleared"}\n'
    exit 0
    ;;
esac

mkdir -p -m 700 "$dir"
id="$(date +%s%N 2>/dev/null || date +%s)-$$"
tmp="$dir/.tmp-$id"
dest=""
trap 'rm -f -- "$tmp" ${dest:+"$dest"}' EXIT

# Read up to 24 MiB + 1 byte and always drain any remaining data so the copying app never gets SIGPIPE.
head -c 25165825 > "$tmp" || true
cat >/dev/null 2>&1 || true

detect_image() {
  _hex="$(od -An -tx1 -N12 "$1" 2>/dev/null | tr 'A-F' 'a-f' | tr -s ' \n' ' ' | sed 's/^ //')"
  mime="" ext=""
  case "$_hex" in
    "89 50 4e 47"*) mime="image/png"; ext="png" ;;
    "ff d8 ff"*)    mime="image/jpeg"; ext="jpg" ;;
    "47 49 46 38"*) mime="image/gif"; ext="gif" ;;
    "42 4d"*)       mime="image/bmp"; ext="bmp" ;;
    "52 49 46 46"*"57 45 42 50"*) mime="image/webp"; ext="webp" ;;
    "49 49 2a 00"*|"4d 4d 00 2a"*) mime="image/tiff"; ext="tif" ;;
    "3c 73 76 67"*|"3c 3f 78 6d 6c"*) mime="image/svg+xml"; ext="svg" ;;
    *) return 1 ;;
  esac
  return 0
}

save_image() {
  _bytes="$(wc -c < "$tmp" | tr -d ' ')"
  [ "$_bytes" -gt 0 ] && [ "$_bytes" -le 25165824 ] || exit 0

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
      _bytes="$(wc -c < "$tmp" | tr -d ' ')"
    else
      rm -f -- "$conv"
    fi
  fi

  hash="$(sha256sum "$tmp" | awk '{print $1}')"
  dest="$dir/i-$id.$ext"
  mv -- "$tmp" "$dest"
  MIME="$mime" DEST="$dest" HASH="$hash" BYTES="$_bytes" awk 'BEGIN {
    p = ENVIRON["DEST"]; gsub(/\\/, "&&", p); gsub(/"/, "\\\"", p);
    printf "{\"kind\":\"image\",\"mime\":\"%s\",\"path\":\"%s\",\"hash\":\"%s\",\"bytes\":%s}\n",
      ENVIRON["MIME"], p, ENVIRON["HASH"], ENVIRON["BYTES"];
  }'
  trap - EXIT
  exit 0
}

[ -s "$tmp" ] || exit 0

# Direct binary image payload (screenshots, image viewers, etc.).
if detect_image "$tmp"; then
  save_image
fi

# Browsers/Electron "Copy Image" often offers text/html (<img ...>) alongside image/png without text/plain.
# When wl-paste without --type picked non-plain text (e.g. text/html), prefer the image payload if offered.
check_browser_image=0
case "${CLIPBOARD_TYPE:-}" in
  text/plain|text/plain\;*) check_browser_image=0 ;;
  text/html|text/html\;*)   check_browser_image=1 ;;
  "")
    if head -c 512 "$tmp" | tr 'A-Z' 'a-z' | grep -Eq '<img|<meta|<html|<!doctype'; then
      check_browser_image=1
    fi
    ;;
esac

if [ "$check_browser_image" -eq 1 ]; then
  types="$(wl-paste --list-types 2>/dev/null || true)"
  if ! printf '%s\n' "$types" | grep -Eq '^text/plain(;|$)'; then
    pick=""
    for cand in image/png image/jpeg image/webp image/gif image/bmp image/tiff image/svg+xml; do
      if printf '%s\n' "$types" | grep -qx "$cand"; then
        pick="$cand"
        break
      fi
    done
    if [ -n "$pick" ]; then
      img_tmp="$dir/.img-$id"
      (wl-paste --type "$pick" 2>/dev/null | head -c 25165825 > "$img_tmp") || true
      if [ -s "$img_tmp" ] && detect_image "$img_tmp"; then
        mv -f -- "$img_tmp" "$tmp"
        save_image
      else
        rm -f -- "$img_tmp"
      fi
    fi
  fi
fi

# Plain text capture (capped at 256 KiB).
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
