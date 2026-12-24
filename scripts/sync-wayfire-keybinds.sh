#!/usr/bin/env bash
# Syncs Abricos customizable keybinds into ~/.config/wayfire/wayfire.ini
# while preserving all existing sections, comments, blank lines, and multiline
# backslash continuations.
#
# Usage:
#   sync-wayfire-keybinds.sh '<json_array>'

set -euo pipefail

json_payload="${1:-}"
[[ -n "$json_payload" ]] || { echo "Usage: $0 <json_binds_array>" >&2; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo "python3 is required for sync-wayfire-keybinds.sh" >&2; exit 1; }

xdg_cfg="${XDG_CONFIG_HOME:-$HOME/.config}"
wf_dir="$xdg_cfg/wayfire"
wf_file="$wf_dir/wayfire.ini"
legacy_file="$xdg_cfg/wayfire.ini"

python3 - "$json_payload" "$wf_file" "$legacy_file" <<'PY'
import json
import os
import re
import stat
import sys
import tempfile

raw_json, wf_file, legacy_file = sys.argv[1:4]

ALLOWED_MODS = {"SUPER", "CTRL", "ALT", "SHIFT"}
MOD_ORDER = ["SUPER", "CTRL", "ALT", "SHIFT"]
MOD_WF = {
    "SUPER": "<super>",
    "CTRL": "<ctrl>",
    "ALT": "<alt>",
    "SHIFT": "<shift>",
}
KEY_MAP = {
    "escape": "KEY_ESC",
    "esc": "KEY_ESC",
    "return": "KEY_ENTER",
    "enter": "KEY_ENTER",
    "backspace": "KEY_BACKSPACE",
    "tab": "KEY_TAB",
    "space": "KEY_SPACE",
    "delete": "KEY_DELETE",
    "insert": "KEY_INSERT",
    "home": "KEY_HOME",
    "end": "KEY_END",
    "prior": "KEY_PAGEUP",
    "next": "KEY_PAGEDOWN",
    "up": "KEY_UP",
    "down": "KEY_DOWN",
    "left": "KEY_LEFT",
    "right": "KEY_RIGHT",
    "print": "KEY_SYSRQ",
    "minus": "KEY_MINUS",
    "equal": "KEY_EQUAL",
    "bracketleft": "KEY_LEFTBRACE",
    "bracketright": "KEY_RIGHTBRACE",
    "semicolon": "KEY_SEMICOLON",
    "apostrophe": "KEY_APOSTROPHE",
    "comma": "KEY_COMMA",
    "period": "KEY_DOT",
    "slash": "KEY_SLASH",
    "grave": "KEY_GRAVE",
    "backslash": "KEY_BACKSLASH",
}
REQUIRED_PLUGINS = ["autostart", "command", "foreign-toplevel", "ipc", "ipc-rules"]
DEFAULT_PLUGINS = (
    "alpha animate autostart command decoration foreign-toplevel grid "
    "gtk-shell ipc ipc-rules move oswitch place resize session-lock "
    "shortcuts-inhibit switcher window-rules"
)

SECTION_RE = re.compile(r"^\s*\[([^\[\]]+)\]\s*(?:#.*)?$")
KV_RE = re.compile(r"^\s*([A-Za-z0-9_.\-]+)\s*=\s*(.*)$")
SAFE_ID_RE = re.compile(r"[^a-zA-Z0-9_]+")
KEY_PASSTHROUGH_RE = re.compile(r"^KEY_[A-Z0-9_]+$")
FKEY_RE = re.compile(r"^F([1-9]|1[0-2])$", re.IGNORECASE)

try:
    items = json.loads(raw_json)
except Exception as exc:
    sys.stderr.write(f"Invalid keybinds JSON: {exc}\n")
    sys.exit(2)

if not isinstance(items, list):
    sys.stderr.write("Expected a JSON array of keybind entries.\n")
    sys.exit(2)


def to_wf_key(key):
    if len(key) == 1 and "a" <= key.lower() <= "z":
        return f"KEY_{key.upper()}"
    if len(key) == 1 and "0" <= key <= "9":
        return f"KEY_{key}"
    m_fn = FKEY_RE.match(key)
    if m_fn:
        return f"KEY_F{m_fn.group(1)}"
    if KEY_PASSTHROUGH_RE.match(key):
        return key
    mapped = KEY_MAP.get(key.lower())
    if mapped:
        return mapped
    return None


def to_wf_binding(mods_str, key):
    raw_mods = str(mods_str or "").strip()
    seen = set()
    if raw_mods and raw_mods.upper() != "NONE":
        for tok in raw_mods.split("+"):
            p = tok.strip().upper()
            if not p:
                continue
            if p not in ALLOWED_MODS:
                sys.stderr.write(f"Rejected invalid modifier: {p}\n")
                sys.exit(2)
            seen.add(p)

    # Standalone Super tap
    if key in ("Super_L", "Super_R") and (not seen or seen == {"SUPER"}):
        return "<super>"

    wf_key = to_wf_key(key)
    if not wf_key:
        sys.stderr.write(f"Rejected unsupported key name: {key}\n")
        sys.exit(2)

    parts = [MOD_WF[m] for m in MOD_ORDER if m in seen]
    parts.append(wf_key)
    return " ".join(parts)


bind_lines = []
used_ids = set()
for idx, entry in enumerate(items):
    if not isinstance(entry, dict):
        continue
    mode = str(entry.get("mode", "bind")).strip()
    if mode not in ("bind", "bindr"):
        sys.stderr.write(f"Rejected invalid bind mode: {mode}\n")
        sys.exit(2)
    key = str(entry.get("key", "")).strip()
    if not key:
        sys.stderr.write("Rejected empty key name\n")
        sys.exit(2)
    cmd = str(entry.get("cmd", "")).strip()
    if (
        not (cmd.startswith("abricos-wayfire ") or cmd.startswith("abricos "))
        or "\n" in cmd
        or "\r" in cmd
        or "\x00" in cmd
    ):
        sys.stderr.write(f"Rejected invalid command: {cmd}\n")
        sys.exit(2)

    raw_id = str(entry.get("id", "")).strip()
    safe_id = SAFE_ID_RE.sub("_", raw_id).strip("_").lower() if raw_id else f"bind_{idx + 1}"
    if not safe_id:
        safe_id = f"bind_{idx + 1}"
    base_id = safe_id
    suffix = 2
    while safe_id in used_ids:
        safe_id = f"{base_id}_{suffix}"
        suffix += 1
    used_ids.add(safe_id)

    wf_binding = to_wf_binding(entry.get("mods", ""), key)
    bind_lines.append(f"binding_abricos_{safe_id} = {wf_binding}")
    bind_lines.append(f"command_abricos_{safe_id} = {cmd}")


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
    """Yield (start, end_inclusive, key_lower_or_None) respecting trailing '\\' continuations."""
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


def trim_trailing_blanks(lines):
    trimmed = list(lines)
    while trimmed and trimmed[-1].strip() == "":
        trimmed.pop()
    return trimmed


def insert_before_trailing_blanks(lines, extra):
    trailing = []
    body = list(lines)
    while body and body[-1].strip() == "":
        trailing.insert(0, body.pop())
    body.extend(extra)
    body.extend(trailing)
    return body


def update_core(sec):
    lines = list(sec["lines"])
    has_plugins = False
    has_xwayland = False
    out = []

    for start, end, key in iter_entries(lines):
        chunk = lines[start : end + 1]
        if key == "xwayland":
            has_xwayland = True
            out.extend(chunk)
        elif key == "plugins":
            has_plugins = True
            # Collect all plugin tokens across single-line or multiline value
            m0 = KV_RE.match(chunk[0])
            val_parts = [m0.group(2)] + chunk[1:]
            tokens = []
            for vp in val_parts:
                part = vp.rstrip()
                if part.endswith("\\"):
                    part = part[:-1]
                tokens.extend(t for t in part.split() if t)
            missing = [p for p in REQUIRED_PLUGINS if p not in tokens]
            if not missing:
                out.extend(chunk)
            elif len(chunk) > 1:
                # Preserve existing multiline layout and indentation
                last_nonblank = len(chunk) - 1
                while last_nonblank > 0 and chunk[last_nonblank].strip() == "":
                    last_nonblank -= 1
                indent_match = re.match(r"^(\s*)", chunk[last_nonblank])
                indent = indent_match.group(1) if indent_match else "  "
                if not indent:
                    indent = "  "
                for k in range(last_nonblank):
                    out.append(chunk[k])
                base_last = chunk[last_nonblank].rstrip()
                if base_last.endswith("\\"):
                    out.append(base_last)
                else:
                    out.append(base_last + " \\")
                for idx_m, p in enumerate(missing):
                    suffix = " \\" if idx_m < len(missing) - 1 else ""
                    out.append(f"{indent}{p}{suffix}")
                for k in range(last_nonblank + 1, len(chunk)):
                    out.append(chunk[k])
            else:
                base = chunk[0].rstrip()
                sep = " " if not base.endswith(("=", " ", "\t")) else ""
                out.append(f"{base}{sep}{' '.join(missing)}")
        else:
            out.extend(chunk)

    additions = []
    if not has_plugins:
        additions.append(f"plugins = {DEFAULT_PLUGINS}")
    if not has_xwayland:
        additions.append("xwayland = lazy")
    if additions:
        out = insert_before_trailing_blanks(out, additions)
    sec["lines"] = out


def update_autostart(sec):
    lines = list(sec["lines"])
    has_wf_shell = False
    has_dbus_env = False
    has_abricos = False
    out = []

    for start, end, key in iter_entries(lines):
        chunk = lines[start : end + 1]
        if key is not None:
            joined = " ".join(chunk)
            if "dbus-update-activation-environment" in joined:
                has_dbus_env = True
        if key == "autostart_wf_shell":
            has_wf_shell = True
            m0 = KV_RE.match(chunk[0])
            val = m0.group(2).strip().lower() if m0 else ""
            if len(chunk) == 1 and val == "false":
                out.extend(chunk)
            else:
                out.append("autostart_wf_shell = false")
        elif key == "abricos":
            if not has_abricos:
                has_abricos = True
                m0 = KV_RE.match(chunk[0])
                val = m0.group(2).strip() if m0 else ""
                if len(chunk) == 1 and val == "abricos-wayfire":
                    out.extend(chunk)
                else:
                    out.append("abricos = abricos-wayfire")
        else:
            out.extend(chunk)

    additions = []
    if not has_wf_shell:
        additions.append("autostart_wf_shell = false")
    if not has_dbus_env:
        additions.append(
            "0_abricos_env = dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP"
        )
    if not has_abricos:
        additions.append("abricos = abricos-wayfire")
    if additions:
        out = insert_before_trailing_blanks(out, additions)
    sec["lines"] = out


def update_command(sec):
    lines = list(sec["lines"])
    kept = []
    in_block = False
    i = 0
    n = len(lines)
    while i < n:
        ln = lines[i]
        stripped = ln.strip()
        if stripped.startswith("# BEGIN ABRICOS KEYBINDS"):
            in_block = True
            i += 1
            continue
        if in_block:
            if stripped.startswith("# END ABRICOS KEYBINDS"):
                in_block = False
            i += 1
            continue
        m = KV_RE.match(ln)
        if m:
            k = m.group(1).strip().lower()
            j = i
            while j < n - 1 and lines[j].rstrip().endswith("\\"):
                j += 1
            if k.startswith("binding_abricos_") or k.startswith("command_abricos_"):
                i = j + 1
                continue
            kept.extend(lines[i : j + 1])
            i = j + 1
            continue
        kept.append(ln)
        i += 1

    kept = trim_trailing_blanks(kept)
    out = list(kept)
    if out:
        out.append("")
    out.append("# BEGIN ABRICOS KEYBINDS (managed by Abricos Settings -> System)")
    out.extend(bind_lines)
    out.append("# END ABRICOS KEYBINDS")
    sec["lines"] = out


def update_animate(sec):
    lines = list(sec["lines"])
    target_val = 'type equals "overlay" & !(app_id contains "abricos")'
    has_fade = False
    out = []
    for start, end, key in iter_entries(lines):
        chunk = lines[start : end + 1]
        if key == "fade_enabled_for":
            has_fade = True
            m0 = KV_RE.match(chunk[0])
            val = m0.group(2).strip() if m0 else ""
            if val in ('type equals "overlay"', "type equals 'overlay'", ""):
                out.append(f"fade_enabled_for = {target_val}")
            else:
                out.extend(chunk)
        else:
            out.extend(chunk)
    if not has_fade:
        out = insert_before_trailing_blanks(out, [f"fade_enabled_for = {target_val}"])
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
    fd, tmp = tempfile.mkstemp(prefix=".abricos-wf.", dir=d)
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
    initial_text = (
        "[core]\n"
        f"plugins = {DEFAULT_PLUGINS}\n"
        "xwayland = lazy\n"
        "\n"
        "[autostart]\n"
        "\n"
        "[animate]\n"
        "\n"
        "[command]\n"
    )

preamble, sections = parse_ini(initial_text)

core_idx, core_sec = find_section(sections, "core")
if core_sec is None:
    core_sec = {"name": "core", "header": "[core]", "lines": []}
    sections.insert(0, core_sec)
    core_idx = 0
update_core(core_sec)

auto_idx, auto_sec = find_section(sections, "autostart")
if auto_sec is None:
    auto_sec = {"name": "autostart", "header": "[autostart]", "lines": []}
    sections.insert(core_idx + 1, auto_sec)
    auto_idx = core_idx + 1
update_autostart(auto_sec)

anim_idx, anim_sec = find_section(sections, "animate")
if anim_sec is None:
    anim_sec = {"name": "animate", "header": "[animate]", "lines": []}
    sections.insert(auto_idx + 1, anim_sec)
update_animate(anim_sec)

cmd_idx, cmd_sec = find_section(sections, "command")
if cmd_sec is None:
    cmd_sec = {"name": "command", "header": "[command]", "lines": []}
    sections.append(cmd_sec)
update_command(cmd_sec)

new_content = render_ini(preamble, sections)
write_if_changed(wf_file, new_content, mode=file_mode)
PY
