#!/usr/bin/env bash
# Syncs Abricos customizable keybinds into ~/.config/mango_conf/cfg/abricos-quickshell.conf
# inside a managed # BEGIN ABRICOS KEYBINDS ... # END ABRICOS KEYBINDS block,
# strips legacy un-bracketed Abricos binds, and reloads mango_stacking if anything changed.
#
# Usage:
#   sync-mango-keybinds.sh '<json_array>'

set -euo pipefail

json_payload="${1:-}"
layout_mode="${2:-}"
[[ -n "$json_payload" ]] || { echo "Usage: $0 <json_binds_array> [stacking|tile]" >&2; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo "python3 is required for sync-mango-keybinds.sh" >&2; exit 1; }

mango_dir="${XDG_CONFIG_HOME:-$HOME/.config}/mango_conf"
cfg_dir="$mango_dir/cfg"
abricos_file="$cfg_dir/abricos-quickshell.conf"
theme_file="$cfg_dir/abricos-theme.conf"
main_file="$mango_dir/config.conf"

mkdir -p "$cfg_dir"

changed=0
if python3 - "$json_payload" "$abricos_file" "$theme_file" "$main_file" "$HOME" "$layout_mode" <<'PY'
import json, os, re, sys, tempfile

raw_json, abricos_file, theme_file, main_file, home, layout_mode = sys.argv[1:7]
layout_mode = layout_mode.strip().lower()
if layout_mode not in ("", "stacking", "tile"):
    sys.stderr.write(f"Rejected invalid layout mode: {layout_mode}\n")
    sys.exit(2)
allowed_mods = {"SUPER", "CTRL", "ALT", "SHIFT"}
mod_order = ["SUPER", "CTRL", "ALT", "SHIFT"]
key_re = re.compile(r"^(?:[A-Za-z0-9_]+|code:[0-9]+)$")

try:
    items = json.loads(raw_json)
except Exception as exc:
    sys.stderr.write(f"Invalid keybinds JSON: {exc}\n")
    sys.exit(2)

if not isinstance(items, list):
    sys.stderr.write("Expected a JSON array of keybind entries.\n")
    sys.exit(2)

bind_lines = []
for entry in items:
    if not isinstance(entry, dict):
        continue
    mode = str(entry.get("mode", "bind")).strip()
    if mode not in ("bind", "bindr"):
        sys.stderr.write(f"Rejected invalid bind mode: {mode}\n")
        sys.exit(2)
    raw_mods = str(entry.get("mods", "")).strip()
    if raw_mods == "" or raw_mods.upper() == "NONE":
        mods = "NONE"
    else:
        parts = [p.strip().upper() for p in raw_mods.split("+") if p.strip()]
        seen = set()
        for p in parts:
            if p not in allowed_mods:
                sys.stderr.write(f"Rejected invalid modifier: {p}\n")
                sys.exit(2)
            seen.add(p)
        mods = "+".join(m for m in mod_order if m in seen) or "NONE"
    key = str(entry.get("key", "")).strip()
    if not key_re.match(key):
        sys.stderr.write(f"Rejected invalid key name: {key}\n")
        sys.exit(2)
    cmd = str(entry.get("cmd", "")).strip()
    if not (cmd.startswith("abricos-mango_stacking ") or cmd.startswith("abricos ")) or "\n" in cmd or "\r" in cmd:
        sys.stderr.write(f"Rejected invalid command: {cmd}\n")
        sys.exit(2)
    bind_lines.append(f"{mode}={mods},{key},spawn,{cmd}")

def write_if_changed(path, content):
    old = None
    if os.path.isfile(path):
        with open(path, "r", encoding="utf-8", errors="replace") as f:
            old = f.read()
    if old == content:
        return False
    d = os.path.dirname(path)
    os.makedirs(d, exist_ok=True)
    fd, tmp = tempfile.mkstemp(prefix=".abricos-kb.", dir=d)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(content)
        os.replace(tmp, path)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)
    return True

any_changed = False

# Strip legacy workspace binds from abricos-theme.conf if present.
legacy_theme_bind = re.compile(r"^\s*bind\s*=.*abricos(?:-mango(?:_stacking)?)? ipc call bar (?:next|prev)Workspace(?:\s|$)")
if os.path.isfile(theme_file):
    with open(theme_file, "r", encoding="utf-8", errors="replace") as f:
        tlines = f.read().splitlines()
    filtered_t = [ln for ln in tlines if not legacy_theme_bind.match(ln)]
    if len(filtered_t) != len(tlines):
        new_t = ("\n".join(filtered_t) + "\n") if filtered_t else ""
        if write_if_changed(theme_file, new_t):
            any_changed = True

# Detect whether config.conf uses a cfg/*.conf glob.
has_cfg_glob = False
main_text = ""
if os.path.isfile(main_file):
    with open(main_file, "r", encoding="utf-8", errors="replace") as f:
        main_text = f.read()
    has_cfg_glob = bool(re.search(r"^\s*source\s*=.*cfg/\*\.conf(?:\s|$)", main_text, re.M))

# Read and clean existing abricos-quickshell.conf.
old_lines = []
if os.path.isfile(abricos_file):
    with open(abricos_file, "r", encoding="utf-8", errors="replace") as f:
        old_lines = f.read().splitlines()

legacy_abricos_bind = re.compile(r"^\s*bindr?\s*=.*spawn\s*,\s*abricos(?:-mango(?:_stacking)?)?\s+(?:ipc\s+call\s+bar\s+|screenshot(?:\s|$))")
theme_src_re = re.compile(r"^\s*source\s*=.*abricos-theme\.conf(?:\s|$)")
abricos_src_re = re.compile(r"^\s*source\s*=.*abricos-quickshell\.conf(?:\s|$)")

kept = []
in_block = False
for ln in old_lines:
    stripped = ln.strip()
    if stripped.startswith("# BEGIN ABRICOS KEYBINDS"):
        in_block = True
        continue
    if in_block:
        if stripped.startswith("# END ABRICOS KEYBINDS"):
            in_block = False
        continue
    if legacy_abricos_bind.match(ln):
        continue
    if has_cfg_glob and theme_src_re.match(ln):
        continue
    kept.append(ln)

# Ensure required exec_once, XWayland lazy mode, and Abricos layer rules exist.
portal_line = "exec_once = dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP"
xwayland_line = "xwayland_persistence=0"
layer_rule_line = "layer_rule=no_animation:1,no_blur:1,layer_name:^(abricos|quickshell)-"
shell_line = "exec_once = abricos-mango_stacking"

# Deduplicate/normalize managed xwayland_persistence and Abricos layer_rule lines.
xwayland_re = re.compile(r"^\s*xwayland_persistence\s*=")
layer_rule_re = re.compile(r"^\s*layer_rule\s*=.*layer_name:\^\(abricos\|quickshell\)-")
kept = [ln for ln in kept if not xwayland_re.match(ln) and not layer_rule_re.match(ln)]

# Place non-source kept lines before the keybind block, and source lines after it.
non_source = [ln for ln in kept if not re.match(r"^\s*source\s*=", ln)]
source_lines = [ln for ln in kept if re.match(r"^\s*source\s*=", ln)]

# Upgrade old `exec_once = abricos` lines cleanly to `exec_once = abricos-mango_stacking` and deduplicate.
legacy_exec_re = re.compile(r"^(\s*exec_once\s*=\s*)abricos(?:-mango)?(?=\s|$)(.*)$")
mango_exec_re = re.compile(r"^\s*exec_once\s*=\s*abricos-mango_stacking(?:\s|$)")
upgraded_non_source = []
seen_mango_exec = False
for ln in non_source:
    if mango_exec_re.match(ln):
        if seen_mango_exec:
            continue
        seen_mango_exec = True
        upgraded_non_source.append(ln)
    else:
        m = legacy_exec_re.match(ln)
        if m:
            if seen_mango_exec:
                continue
            seen_mango_exec = True
            upgraded_non_source.append(f"{m.group(1)}abricos-mango_stacking{m.group(2)}")
        else:
            upgraded_non_source.append(ln)
non_source = upgraded_non_source

prefix = []
if not any("dbus-update-activation-environment" in ln for ln in non_source):
    prefix.append(portal_line)
if not seen_mango_exec:
    prefix.append(shell_line)

out_lines = []
out_lines.extend(prefix)
# Trim duplicate blank lines around the block cleanly.
while non_source and non_source[-1].strip() == "":
    non_source.pop()
out_lines.extend(non_source)
out_lines.append(xwayland_line)
out_lines.append(layer_rule_line)
out_lines.append("# BEGIN ABRICOS KEYBINDS (managed by Abricos Settings -> System)")
out_lines.extend(bind_lines)
out_lines.append("# END ABRICOS KEYBINDS")
out_lines.extend(source_lines)

new_abricos = "\n".join(out_lines) + "\n"

# Build updated config.conf:
#   1) Ensure abricos-quickshell.conf is sourced once (unless cfg/*.conf glob is active).
#   2) When layout_mode is "stacking" or "tile", toggle existing `source = ./cfg/stacking.conf`
#      and `source = ./cfg/tile.conf` lines by commenting out the inactive one while preserving
#      indentation and all other lines (never modifying the contents of stacking.conf / tile.conf).
tile_src_re = re.compile(
    r"^(\s*)(?:#+\s*)?((?:source|source_optional)\s*=\s*(?:[^\s#]*/)?tile\.conf(?:\s*(?:#.*)?))$"
)
stacking_src_re = re.compile(
    r"^(\s*)(?:#+\s*)?((?:source|source_optional)\s*=\s*(?:[^\s#]*/)?stacking\.conf(?:\s*(?:#.*)?))$"
)

new_main = None
if os.path.isfile(main_file):
    mlines = main_text.splitlines()
    if has_cfg_glob:
        base_mlines = [ln for ln in mlines if not theme_src_re.match(ln) and not abricos_src_re.match(ln)]
    else:
        filtered_m = [ln for ln in mlines if not theme_src_re.match(ln)]
        seen_src = False
        base_mlines = []
        for ln in filtered_m:
            if abricos_src_re.match(ln):
                if seen_src:
                    continue
                seen_src = True
            base_mlines.append(ln)
        if not seen_src:
            base_mlines.append("source = ./cfg/abricos-quickshell.conf")

    if layout_mode in ("stacking", "tile"):
        toggled_mlines = []
        for ln in base_mlines:
            mt = tile_src_re.match(ln)
            if mt:
                indent, stmt = mt.group(1), mt.group(2)
                toggled_mlines.append(f"{indent}{stmt}" if layout_mode == "tile" else f"{indent}# {stmt}")
                continue
            ms = stacking_src_re.match(ln)
            if ms:
                indent, stmt = ms.group(1), ms.group(2)
                toggled_mlines.append(f"{indent}{stmt}" if layout_mode == "stacking" else f"{indent}# {stmt}")
                continue
            toggled_mlines.append(ln)
        base_mlines = toggled_mlines

    new_main = ("\n".join(base_mlines) + "\n") if base_mlines else ""

# Order writes so tile.conf and abricos-quickshell.conf never simultaneously claim SUPER+1..9.
if layout_mode == "stacking":
    if new_main is not None and write_if_changed(main_file, new_main):
        any_changed = True
    if write_if_changed(abricos_file, new_abricos):
        any_changed = True
else:
    if write_if_changed(abricos_file, new_abricos):
        any_changed = True
    if new_main is not None and write_if_changed(main_file, new_main):
        any_changed = True

if not any_changed:
    sys.exit(0)
sys.exit(42)
PY
then
  changed=0
else
  rc=$?
  if (( rc == 42 )); then
    changed=1
  else
    exit "$rc"
  fi
fi

if (( changed )) && command -v mmsg >/dev/null 2>&1 && [[ -n "${MANGO_INSTANCE_SIGNATURE:-}${WAYLAND_DISPLAY:-}" ]]; then
  mmsg dispatch reload_config >/dev/null 2>&1 || mmsg -d reload_config >/dev/null 2>&1 || true
fi
