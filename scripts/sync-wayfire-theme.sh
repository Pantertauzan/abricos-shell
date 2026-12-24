#!/usr/bin/env bash
# Syncs Abricos theme colors to Wayfire window titlebars ([pixdecor] + fallback [decoration])
# inside ~/.config/wayfire/wayfire.ini, preserving all user sections, comments, and multiline
# backslash continuations. When libpixdecor.so is installed, enables `pixdecor` and disables
# conflicting `decoration` in [core] plugins automatically.
#
# Usage:
#   sync-wayfire-theme.sh --fg "#1E2B52" --bg "#28396B" --fg-text "#F2F5FF" \
#                         --bg-text "#F2F5FF" --button "#F2F5FF" --accent "#A9C0FF" [--radius 12]

set -euo pipefail

fg=""
bg=""
fg_text=""
bg_text=""
button=""
accent=""
radius=""
force_pixdecor=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --fg)       fg="${2:-}"; shift 2 ;;
    --bg)       bg="${2:-}"; shift 2 ;;
    --fg-text)  fg_text="${2:-}"; shift 2 ;;
    --bg-text)  bg_text="${2:-}"; shift 2 ;;
    --button)   button="${2:-}"; shift 2 ;;
    --accent)   accent="${2:-}"; shift 2 ;;
    --radius)   radius="${2:-}"; shift 2 ;;
    --pixdecor) force_pixdecor="${2:-}"; shift 2 ;;
    -h|--help)
      sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 2
      ;;
  esac
done

[[ -n "$fg" && -n "$bg" && -n "$fg_text" ]] || {
  echo "Usage: $0 --fg HEX --bg HEX --fg-text HEX [--bg-text HEX] [--button HEX] [--accent HEX] [--radius INT]" >&2
  exit 2
}
command -v python3 >/dev/null 2>&1 || { echo "python3 is required for sync-wayfire-theme.sh" >&2; exit 1; }

xdg_cfg="${XDG_CONFIG_HOME:-$HOME/.config}"
xdg_data="${XDG_DATA_HOME:-$HOME/.local/share}"
wf_file="$xdg_cfg/wayfire/wayfire.ini"
legacy_file="$xdg_cfg/wayfire.ini"

has_pixdecor="0"
if [[ "$force_pixdecor" == "1" || "$force_pixdecor" == "true" ]]; then
  has_pixdecor="1"
elif [[ "$force_pixdecor" == "0" || "$force_pixdecor" == "false" ]]; then
  has_pixdecor="0"
else
  for candidate in \
    "/usr/lib/wayfire/libpixdecor.so" \
    "/usr/lib64/wayfire/libpixdecor.so" \
    "/usr/local/lib/wayfire/libpixdecor.so" \
    "$xdg_data/wayfire/plugin-manager/lib/wayfire/libpixdecor.so" \
    "$xdg_data/wayfire/plugin-manager/lib64/wayfire/libpixdecor.so"; do
    if [[ -f "$candidate" ]]; then
      has_pixdecor="1"
      break
    fi
  done
fi

python3 - "$wf_file" "$legacy_file" "$has_pixdecor" "$fg" "$bg" "$fg_text" "${bg_text:-$fg_text}" "${button:-$fg_text}" "${accent:-$fg}" "$radius" <<'PY'
import os
import re
import stat
import sys
import tempfile

(
    wf_file,
    legacy_file,
    has_pixdecor_str,
    fg_hex,
    bg_hex,
    fg_text_hex,
    bg_text_hex,
    button_hex,
    accent_hex,
    radius_str,
) = sys.argv[1:11]

has_pixdecor = has_pixdecor_str == "1"
SECTION_RE = re.compile(r"^\s*\[([^\[\]]+)\]\s*(?:#.*)?$")
KV_RE = re.compile(r"^\s*([A-Za-z0-9_.\-]+)\s*=\s*(.*)$")
HEX_RE = re.compile(r"^#?([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$")


def parse_hex_rgba(raw, alpha_override=None):
    m = HEX_RE.match(str(raw or "").strip())
    if not m:
        sys.stderr.write(f"Invalid hex color: {raw}\n")
        sys.exit(2)
    h = m.group(1)
    r = int(h[0:2], 16) / 255.0
    g = int(h[2:4], 16) / 255.0
    b = int(h[4:6], 16) / 255.0
    a = int(h[6:8], 16) / 255.0 if len(h) == 8 else 1.0
    if alpha_override is not None:
        a = alpha_override
    return (r, g, b, a)


def fmt_wf_color(rgba):
    return f"{rgba[0]:.4f} {rgba[1]:.4f} {rgba[2]:.4f} {rgba[3]:.4f}"


def fmt_hex8(rgba):
    return "#{:02x}{:02x}{:02x}{:02x}".format(
        round(rgba[0] * 255),
        round(rgba[1] * 255),
        round(rgba[2] * 255),
        round(rgba[3] * 255),
    )


fg_rgba = parse_hex_rgba(fg_hex, 1.0)
bg_rgba = parse_hex_rgba(bg_hex, 1.0)
fg_text_rgba = parse_hex_rgba(fg_text_hex, 1.0)
bg_text_rgba = parse_hex_rgba(bg_text_hex, 0.68)
button_rgba = parse_hex_rgba(button_hex, 1.0)
accent_rgba = parse_hex_rgba(accent_hex, 1.0)

try:
    corner_radius = max(0, min(20, int(radius_str))) if str(radius_str).strip() != "" else None
except ValueError:
    corner_radius = None


def parse_ini(text):
    lines = text.splitlines()
    preamble = []
    sections = []
    cur = None
    for ln in lines:
        m = SECTION_RE.match(ln)
        if m:
            cur = {"name": m.group(1).strip().lower(), "header": ln, "lines": []}
            sections.append(cur)
        elif cur is None:
            preamble.append(ln)
        else:
            cur["lines"].append(ln)
    return preamble, sections


def find_section(sections, name):
    target = name.lower()
    for i, sec in enumerate(sections):
        if sec["name"] == target:
            return i, sec
    return -1, None


def iter_entries(lines):
    i = 0
    n = len(lines)
    while i < n:
        ln = lines[i]
        stripped = ln.lstrip()
        if not stripped or stripped.startswith("#") or stripped.startswith(";"):
            yield i, i, None
            i += 1
            continue
        m = KV_RE.match(ln)
        if m:
            j = i
            while j < n - 1 and lines[j].rstrip().endswith("\\"):
                j += 1
            yield i, j, m.group(1).strip().lower()
            i = j + 1
        else:
            yield i, i, None
            i += 1


def insert_before_trailing_blanks(lines, extra):
    trailing = []
    body = list(lines)
    while body and body[-1].strip() == "":
        trailing.insert(0, body.pop())
    body.extend(extra)
    body.extend(trailing)
    return body


def update_core_plugins(sec):
    """When pixdecor is installed, replace `decoration` with `pixdecor` cleanly."""
    if not has_pixdecor:
        return
    lines = list(sec["lines"])
    out = []
    for start, end, key in iter_entries(lines):
        chunk = lines[start : end + 1]
        if key != "plugins":
            out.extend(chunk)
            continue
        m0 = KV_RE.match(chunk[0])
        val_parts = [m0.group(2)] + chunk[1:]
        tokens = []
        for vp in val_parts:
            part = vp.rstrip()
            if part.endswith("\\"):
                part = part[:-1]
            tokens.extend(t for t in part.split() if t)
        has_pd = "pixdecor" in tokens
        has_dec = "decoration" in tokens
        if has_pd and not has_dec:
            out.extend(chunk)
            continue
        if len(chunk) > 1:
            # Update multiline plugins list in place preserving indentation.
            new_chunk = []
            replaced_pd = has_pd
            for ci, line in enumerate(chunk):
                if ci == 0:
                    prefix = line[: line.index("=") + 1]
                    rhs = line[line.index("=") + 1 :]
                else:
                    prefix = ""
                    rhs = line
                had_bs = rhs.rstrip().endswith("\\")
                lead_ws = re.match(r"^(\s*)", rhs).group(1)
                core_rhs = rhs.rstrip()
                if had_bs:
                    core_rhs = core_rhs[:-1].rstrip()
                toks = [t for t in core_rhs.split() if t]
                new_toks = []
                for t in toks:
                    if t == "decoration":
                        if not replaced_pd:
                            new_toks.append("pixdecor")
                            replaced_pd = True
                    else:
                        new_toks.append(t)
                if ci == 0:
                    body = " ".join(new_toks)
                    rebuilt = f"{prefix} {body}".rstrip() if body else prefix.rstrip()
                    if had_bs:
                        rebuilt += " \\"
                    new_chunk.append(rebuilt)
                elif new_toks:
                    rebuilt = f"{lead_ws}{' '.join(new_toks)}"
                    if had_bs:
                        rebuilt += " \\"
                    new_chunk.append(rebuilt)
            if not replaced_pd:
                last_idx = len(new_chunk) - 1
                while last_idx > 0 and new_chunk[last_idx].strip() == "":
                    last_idx -= 1
                indent = re.match(r"^(\s*)", new_chunk[last_idx]).group(1) or "  "
                base_last = new_chunk[last_idx].rstrip()
                if not base_last.endswith("\\"):
                    new_chunk[last_idx] = base_last + " \\"
                new_chunk.insert(last_idx + 1, f"{indent}pixdecor")
            # Ensure final non-empty line does not have a dangling backslash
            last_idx = len(new_chunk) - 1
            while last_idx >= 0 and new_chunk[last_idx].strip() == "":
                last_idx -= 1
            if last_idx >= 0 and new_chunk[last_idx].rstrip().endswith("\\"):
                new_chunk[last_idx] = new_chunk[last_idx].rstrip()[:-1].rstrip()
            out.extend(new_chunk)
        else:
            new_toks = []
            replaced_pd = has_pd
            for t in tokens:
                if t == "decoration":
                    if not replaced_pd:
                        new_toks.append("pixdecor")
                        replaced_pd = True
                else:
                    new_toks.append(t)
            if not replaced_pd:
                new_toks.append("pixdecor")
            out.append("plugins = " + " ".join(new_toks))
    sec["lines"] = out


def upsert_section_keys(sec, updates, defaults_only=None):
    defaults_only = defaults_only or {}
    lines = list(sec["lines"])
    seen = set()
    out = []
    for start, end, key in iter_entries(lines):
        chunk = lines[start : end + 1]
        if key in updates:
            seen.add(key)
            out.append(f"{key} = {updates[key]}")
        else:
            if key in defaults_only:
                seen.add(key)
            out.extend(chunk)
    additions = []
    for k, v in updates.items():
        if k not in seen:
            additions.append(f"{k} = {v}")
    for k, v in defaults_only.items():
        if k not in seen:
            additions.append(f"{k} = {v}")
    if additions:
        out = insert_before_trailing_blanks(out, additions)
    sec["lines"] = out


def render_ini(preamble, sections):
    out = list(preamble)
    for idx, sec in enumerate(sections):
        if (idx > 0 or out) and out and out[-1].strip() != "":
            out.append("")
        out.append(sec["header"])
        out.extend(sec["lines"])
    return "\n".join(out).rstrip("\n") + "\n"


def write_if_changed(path, content, mode=0o644):
    old = None
    if os.path.isfile(path):
        with open(path, "r", encoding="utf-8", errors="replace") as f:
            old = f.read()
        mode = stat.S_IMODE(os.stat(path).st_mode)
    if old == content:
        return False
    d = os.path.dirname(path)
    os.makedirs(d, exist_ok=True)
    fd, tmp = tempfile.mkstemp(prefix=".abricos-wf-theme.", dir=d)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(content)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)
    return True


file_mode = 0o644
if os.path.isfile(wf_file):
    with open(wf_file, "r", encoding="utf-8", errors="replace") as f:
        initial_text = f.read()
    file_mode = stat.S_IMODE(os.stat(wf_file).st_mode)
elif os.path.isfile(legacy_file):
    with open(legacy_file, "r", encoding="utf-8", errors="replace") as f:
        initial_text = f.read()
    file_mode = stat.S_IMODE(os.stat(legacy_file).st_mode)
else:
    initial_text = "[core]\n"

preamble, sections = parse_ini(initial_text)

_, core_sec = find_section(sections, "core")
if core_sec is not None:
    update_core_plugins(core_sec)

pixdecor_updates = {
    "fg_color": fmt_wf_color(fg_rgba),
    "bg_color": fmt_wf_color(bg_rgba),
    "fg_text_color": fmt_wf_color(fg_text_rgba),
    "bg_text_color": fmt_wf_color(bg_text_rgba),
    "button_color": fmt_wf_color(button_rgba),
    "effect_color": fmt_wf_color(accent_rgba),
}
pixdecor_defaults = {
    "border_size": "2",
    "overlay_engine": "rounded_corners",
    "rounded_corner_radius": str(corner_radius if corner_radius is not None else 10),
}
if corner_radius is not None:
    pixdecor_updates["rounded_corner_radius"] = str(corner_radius)

_, pd_sec = find_section(sections, "pixdecor")
if pd_sec is None:
    pd_sec = {"name": "pixdecor", "header": "[pixdecor]", "lines": []}
    sections.append(pd_sec)
upsert_section_keys(pd_sec, pixdecor_updates, pixdecor_defaults)

# Keep built-in [decoration] colors synced too when pixdecor is not yet installed.
if not has_pixdecor:
    dec_updates = {
        "active_color": fmt_hex8(fg_rgba),
        "inactive_color": fmt_hex8(bg_rgba),
        "font_color": fmt_hex8(fg_text_rgba),
    }
    _, dec_sec = find_section(sections, "decoration")
    if dec_sec is None:
        dec_sec = {"name": "decoration", "header": "[decoration]", "lines": []}
        sections.append(dec_sec)
    upsert_section_keys(dec_sec, dec_updates)

new_content = render_ini(preamble, sections)
write_if_changed(wf_file, new_content, mode=file_mode)
PY
