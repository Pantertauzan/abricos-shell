#!/usr/bin/env bash
# Single-file user settings helper for Abricos mango_stacking (~/.config/abricos/mango_stacking/config.json).
# Manages one-time legacy migration, portable export for sharing, and safe import.
#
# Usage:
#   config-share.sh path
#   config-share.sh init <shell_dir> <config_path> [legacy_root]
#   config-share.sh export <config_path> [out_file] [--include-private]
#   config-share.sh import <config_path> <in_file> [--overwrite-private]

set -euo pipefail

mode="${1:-}"
shift || true

default_config_path() {
  if [[ -n "${ABRICOS_CONFIG:-}" ]]; then
    printf '%s\n' "$ABRICOS_CONFIG"
  else
    printf '%s/abricos/mango_stacking/config.json\n' "${XDG_CONFIG_HOME:-$HOME/.config}"
  fi
}

case "$mode" in
  path)
    default_config_path
    exit 0
    ;;

  init)
    shell_dir="${1:-}"
    cfg_path="${2:-$(default_config_path)}"
    legacy_root="${3:-}"
    [[ -n "$shell_dir" && -n "$cfg_path" ]] || { echo "Usage: $0 init <shell_dir> <config_path> [legacy_root]" >&2; exit 2; }
    [[ -f "$cfg_path" ]] && exit 0
    command -v python3 >/dev/null 2>&1 || exit 10

    xdg_cfg_home="${XDG_CONFIG_HOME:-$HOME/.config}"
    python3 - "$shell_dir" "$cfg_path" "$legacy_root" "$HOME" "$xdg_cfg_home" <<'PY'
import glob, json, os, sys

shell_dir, cfg_path, legacy_root, home, xdg_cfg_home = sys.argv[1:6]
builtins = {"mockup-green", "nord-frost", "stardust", "cupcake", "black", "white", "soad", "cross-my-heart", "californication"}
color_keys = [
    "colorIslandBg", "colorCardBg", "colorBadgeFill", "colorForeground", "colorAccent",
    "colorBorder", "colorText", "colorUrgent", "colorCapsule",
]

def portable_path(val):
    if not isinstance(val, str):
        return val
    s = val.strip()
    if home and s.startswith(home.rstrip("/") + "/"):
        return "~/" + s[len(home.rstrip("/")) + 1:]
    return s

legacy_candidates = [os.path.join(shell_dir, "config.json")]
if xdg_cfg_home:
    legacy_candidates.append(os.path.join(xdg_cfg_home, "abricos", "config.json"))
if legacy_root:
    legacy_candidates.append(os.path.join(legacy_root, "abricos", "config.json"))
    legacy_candidates.append(os.path.join(legacy_root, "config.json"))

data = None
for cand in legacy_candidates:
    if os.path.isfile(cand):
        try:
            with open(cand, "r", encoding="utf-8") as f:
                loaded = json.load(f)
            if isinstance(loaded, dict):
                data = loaded
                break
        except Exception:
            pass

custom_themes = []
themes_dir = os.path.join(shell_dir, "themes")
if os.path.isdir(themes_dir):
    for tf in sorted(glob.glob(os.path.join(themes_dir, "*.json"))):
        stem = os.path.splitext(os.path.basename(tf))[0].lower()
        if stem in builtins:
            continue
        try:
            with open(tf, "r", encoding="utf-8") as f:
                raw = json.load(f)
            if not isinstance(raw, dict):
                continue
            entry = {"name": str(raw.get("name") or stem).strip()}
            if not entry["name"]:
                continue
            valid = 0
            for k in color_keys:
                v = str(raw.get(k) or "").strip()
                if v:
                    entry[k] = v.upper()
                    valid += 1
            if valid == 0:
                continue
            wp = portable_path(raw.get("wallpaper") or "")
            if wp:
                entry["wallpaper"] = wp
            custom_themes.append(entry)
        except Exception:
            pass

if data is None and not custom_themes:
    sys.exit(10)

if data is None:
    data = {}

if custom_themes:
    existing = data.get("customThemes")
    merged = list(existing) if isinstance(existing, list) else []
    seen = {str(t.get("name") or "").strip().lower() for t in merged if isinstance(t, dict)}
    for t in custom_themes:
        if t["name"].lower() not in seen:
            merged.append(t)
            seen.add(t["name"].lower())
    data["customThemes"] = merged

if isinstance(data.get("themeWallpaper"), str):
    data["themeWallpaper"] = portable_path(data["themeWallpaper"])

os.makedirs(os.path.dirname(os.path.abspath(cfg_path)), exist_ok=True)
tmp = cfg_path + ".tmp"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=4)
    f.write("\n")
os.replace(tmp, cfg_path)
PY
    ;;

  export)
    cfg_path=""
    out_file=""
    include_private=0
    pos=()
    for arg in "$@"; do
      case "$arg" in
        --include-private|--full) include_private=1 ;;
        -h|--help)
          echo "Usage: abricos export [output_file.json] [--include-private]"
          exit 0
          ;;
        -*)
          echo "Unknown option: $arg" >&2
          exit 2
          ;;
        *) pos+=("$arg") ;;
      esac
    done
    cfg_path="${pos[0]:-$(default_config_path)}"
    out_file="${pos[1]:-$HOME/abricos-config.json}"
    if [[ ! -f "$cfg_path" ]]; then
      echo "No Abricos config found at $cfg_path" >&2
      exit 1
    fi
    command -v python3 >/dev/null 2>&1 || { cp -- "$cfg_path" "$out_file"; echo "$out_file"; exit 0; }

    python3 - "$cfg_path" "$out_file" "$include_private" "$HOME" <<'PY'
import json, os, sys

cfg_path, out_file, include_private, home = sys.argv[1], sys.argv[2], sys.argv[3] == "1", sys.argv[4]
private_keys = {"dockApps", "greeterAutoLogin", "greeterDefaultUser", "greeterMonitor", "weatherLocation", "weatherAutoLocation"}

def portable_path(val):
    if not isinstance(val, str):
        return val
    s = val.strip()
    prefix = home.rstrip("/") + "/"
    if home and s.startswith(prefix):
        return "~/" + s[len(prefix):]
    return s

with open(cfg_path, "r", encoding="utf-8") as f:
    data = json.load(f)
if not isinstance(data, dict):
    sys.stderr.write("Invalid config.json format (expected JSON object).\n")
    sys.exit(1)

exported = {}
for k, v in data.items():
    if not include_private and k in private_keys:
        continue
    if k == "themeWallpaper" and isinstance(v, str):
        exported[k] = portable_path(v)
    elif k == "customThemes" and isinstance(v, list):
        cleaned = []
        for item in v:
            if isinstance(item, dict):
                cp = dict(item)
                if isinstance(cp.get("wallpaper"), str):
                    cp["wallpaper"] = portable_path(cp["wallpaper"])
                cleaned.append(cp)
        exported[k] = cleaned
    elif k == "desktopWidgets" and isinstance(v, list) and not include_private:
        cleaned = []
        for item in v:
            if isinstance(item, dict):
                cp = dict(item)
                cp["screen"] = ""
                cleaned.append(cp)
        exported[k] = cleaned
    else:
        exported[k] = v

out_abs = os.path.abspath(os.path.expanduser(out_file))
os.makedirs(os.path.dirname(out_abs), exist_ok=True)
tmp = out_abs + ".tmp"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(exported, f, indent=4)
    f.write("\n")
os.replace(tmp, out_abs)
print(out_abs)
PY
    ;;

  import)
    overwrite_private=0
    pos=()
    for arg in "$@"; do
      case "$arg" in
        --overwrite-private|--full) overwrite_private=1 ;;
        -h|--help)
          echo "Usage: abricos import <file.json> [--overwrite-private]"
          exit 0
          ;;
        -*)
          echo "Unknown option: $arg" >&2
          exit 2
          ;;
        *) pos+=("$arg") ;;
      esac
    done
    cfg_path="${pos[0]:-}"
    in_file="${pos[1]:-}"
    if [[ -z "$cfg_path" || -z "$in_file" ]]; then
      echo "Usage: abricos import <file.json> [--overwrite-private]" >&2
      exit 2
    fi
    if [[ ! -f "$in_file" ]]; then
      echo "File not found: $in_file" >&2
      exit 1
    fi
    command -v python3 >/dev/null 2>&1 || { echo "python3 is required to validate and import config." >&2; exit 1; }

    python3 - "$cfg_path" "$in_file" "$overwrite_private" <<'PY'
import json, os, shutil, sys

cfg_path, in_file, overwrite_private = sys.argv[1], sys.argv[2], sys.argv[3] == "1"
private_keys = {"dockApps", "greeterAutoLogin", "greeterDefaultUser", "greeterMonitor", "weatherLocation", "weatherAutoLocation"}

try:
    with open(in_file, "r", encoding="utf-8") as f:
        incoming = json.load(f)
except Exception as exc:
    sys.stderr.write(f"Could not parse JSON in {in_file}: {exc}\n")
    sys.exit(1)

if not isinstance(incoming, dict):
    sys.stderr.write("Invalid Abricos config file: root must be a JSON object.\n")
    sys.exit(1)

existing = {}
if os.path.isfile(cfg_path):
    try:
        with open(cfg_path, "r", encoding="utf-8") as f:
            loaded = json.load(f)
            if isinstance(loaded, dict):
                existing = loaded
    except Exception:
        existing = {}
    shutil.copy2(cfg_path, cfg_path + ".bak")

merged = dict(incoming)
if not overwrite_private:
    for pk in private_keys:
        if pk in existing:
            merged[pk] = existing[pk]
        elif pk in merged:
            del merged[pk]

os.makedirs(os.path.dirname(os.path.abspath(cfg_path)), exist_ok=True)
tmp = cfg_path + ".tmp"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(merged, f, indent=4)
    f.write("\n")
os.replace(tmp, cfg_path)
print(cfg_path)
PY
    ;;

  *)
    echo "Usage: $0 path | init <shell_dir> <config_path> [legacy_root] | export <config_path> [out_file] [--include-private] | import <config_path> <in_file> [--overwrite-private]" >&2
    exit 2
    ;;
esac
