#!/usr/bin/env bash
# Event-driven USB storage auto-mounter & file-manager opener for Abricos.
#
# Usage:
#   usb-automount.sh watch          # auto-mount existing/new USB drives & stream JSON lines
#   usb-automount.sh scan           # auto-mount any unmounted USB drives & print one JSON line
#   usb-automount.sh open [target]  # ensure mounted & open mountpoint in the user's file manager
#   usb-automount.sh eject [dev]    # safely unmount (& power-off if idle) a USB drive
#
# Requires: lsblk, python3, and udisksctl (udisks2) for unprivileged auto-mounting.
# Uses udevadm monitor --udev --subsystem-match=block when available (zero polling at idle).

set -uo pipefail

run_scan() {
  local do_mount="${1:-1}"
  python3 - "$do_mount" <<'PY'
import json, os, shutil, subprocess, sys

do_mount = sys.argv[1] == "1"
has_udisks = shutil.which("udisksctl") is not None
SKIP_FS = {"", "swap", "crypto_LUKS", "LVM2_member", "linux_raid_member", "BitLocker"}
SYS_MOUNTS = {"/", "/boot", "/boot/efi", "/efi", "/home", "/usr", "/var", "[SWAP]"}

def run_lsblk():
    try:
        out = subprocess.check_output(
            ["lsblk", "-J", "-o", "NAME,PATH,TYPE,TRAN,RM,HOTPLUG,FSTYPE,LABEL,MOUNTPOINT,SIZE,PKNAME"],
            stderr=subprocess.DEVNULL, text=True, timeout=4
        )
        return json.loads(out).get("blockdevices", [])
    except Exception:
        return []

def is_usb_sysfs(name):
    if not name:
        return False
    base = name.split("/")[-1]
    try:
        real = os.path.realpath(f"/sys/class/block/{base}")
        return "/usb" in real
    except Exception:
        return False

def has_system_mount(node):
    mp = node.get("mountpoint") or ""
    if mp in SYS_MOUNTS:
        return True
    for ch in node.get("children") or []:
        if has_system_mount(ch):
            return True
    return False

def collect_usb(nodes):
    found = []
    for disk in nodes:
        dtype = str(disk.get("type") or "")
        if dtype != "disk":
            continue
        tran = str(disk.get("tran") or "").lower()
        name = str(disk.get("name") or "")
        is_usb = (tran == "usb") or is_usb_sysfs(name)
        if not is_usb or has_system_mount(disk):
            continue
        disk_path = str(disk.get("path") or f"/dev/{name}")
        children = disk.get("children") or []
        parts = []
        def walk_parts(items):
            for ch in items:
                ct = str(ch.get("type") or "")
                sub = ch.get("children") or []
                if ct in ("part", "crypt") and not sub:
                    parts.append(ch)
                elif sub:
                    walk_parts(sub)
        walk_parts(children)
        if not parts:
            parts = [disk]
        for p in parts:
            path = str(p.get("path") or "")
            if not path:
                continue
            fs = str(p.get("fstype") or "").strip()
            mp = str(p.get("mountpoint") or "").strip()
            label = str(p.get("label") or "").strip() or os.path.basename(path)
            size = str(p.get("size") or "").strip()
            found.append({
                "dev": path,
                "disk": disk_path,
                "label": label,
                "fstype": fs,
                "size": size,
                "mount": mp,
                "mounted": bool(mp),
                "mountable": fs not in SKIP_FS,
            })
    return found

devices = collect_usb(run_lsblk())
mounted_any = False
if do_mount and has_udisks:
    for d in devices:
        if d["mountable"] and not d["mounted"]:
            try:
                subprocess.run(
                    ["udisksctl", "mount", "--no-user-interaction", "-b", d["dev"]],
                    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=8
                )
                mounted_any = True
            except Exception:
                pass
    if mounted_any:
        devices = collect_usb(run_lsblk())

print(json.dumps({"devices": devices}, separators=(",", ":")), flush=True)
PY
}

open_dir() {
  local dir="$1"
  [[ -n "$dir" && -d "$dir" ]] || return 1

  # Prefer user's configured default file manager via XDG/gio when bound to a real file manager.
  local mime_app=""
  if command -v xdg-mime >/dev/null 2>&1; then
    mime_app="$(xdg-mime query default inode/directory 2>/dev/null || true)"
  fi
  if [[ -n "$mime_app" ]] && [[ ! "$mime_app" =~ (firefox|chromium|chrome|brave|vivaldi|zen|code) ]]; then
    if command -v gio >/dev/null 2>&1; then
      nohup gio open "$dir" >/dev/null 2>&1 </dev/null &
      return 0
    elif command -v xdg-open >/dev/null 2>&1; then
      nohup xdg-open "$dir" >/dev/null 2>&1 </dev/null &
      return 0
    fi
  fi

  local fm
  for fm in thunar dolphin nautilus nemo pcmanfm-qt pcmanfm cosmic-files caja spacefm krusader xdg-open; do
    if command -v "$fm" >/dev/null 2>&1; then
      nohup "$fm" "$dir" >/dev/null 2>&1 </dev/null &
      return 0
    fi
  done
  return 1
}

eject_device() {
  local target="${1:-}"
  command -v udisksctl >/dev/null 2>&1 || return 1
  local json
  json="$(run_scan 0)"
  python3 - "$json" "$target" <<'PY'
import json, subprocess, sys
data = json.loads(sys.argv[1]).get("devices", [])
target = sys.argv[2].strip()
chosen = [d for d in data if not target or d["dev"] == target or d["disk"] == target]
disks = set()
for d in chosen:
    if d.get("mounted"):
        subprocess.run(["udisksctl", "unmount", "--no-user-interaction", "-b", d["dev"]],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=10)
    if d.get("disk"):
        disks.add(d["disk"])
for disk in disks:
    subprocess.run(["udisksctl", "power-off", "--no-user-interaction", "-b", disk],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=10)
PY
}

mode="${1:-scan}"
case "$mode" in
  scan)
    run_scan 1
    ;;
  open)
    target="${2:-}"
    if [[ -n "$target" && -d "$target" ]]; then
      open_dir "$target"
      exit $?
    fi
    # Ensure plugged USB drives are mounted, then open the first mounted USB mountpoint.
    json="$(run_scan 1)"
    mount_dir="$(python3 - "$json" "$target" <<'PY'
import json, sys
devs = json.loads(sys.argv[1]).get("devices", [])
want = sys.argv[2].strip()
for d in devs:
    if d.get("mounted") and d.get("mount") and (not want or d["dev"] == want or d["mount"] == want):
        print(d["mount"])
        sys.exit(0)
for d in devs:
    if d.get("mounted") and d.get("mount"):
        print(d["mount"])
        sys.exit(0)
PY
    )"
    if [[ -n "$mount_dir" && -d "$mount_dir" ]]; then
      open_dir "$mount_dir"
    else
      open_dir "${HOME:-/}"
    fi
    ;;
  eject)
    eject_device "${2:-}"
    run_scan 0
    ;;
  watch)
    run_scan 1
    if command -v udevadm >/dev/null 2>&1; then
      udev_pid=""
      cleanup() {
        [[ -n "$udev_pid" ]] && kill "$udev_pid" 2>/dev/null || true
      }
      trap cleanup EXIT INT TERM

      # Event-driven monitor: trigger a debounced scan on any block add/remove/change event.
      exec 3< <(udevadm monitor --udev --subsystem-match=block 2>/dev/null)
      udev_pid=$!
      while IFS= read -r line <&3; do
        case "$line" in
          UDEV*add*block*|UDEV*remove*block*|UDEV*change*block*)
            # Drain burst of events for 0.35s so multi-partition sticks settle before scanning once.
            while IFS= read -r -t 0.35 _ <&3; do :; done
            run_scan 1
            ;;
        esac
      done
    else
      while sleep 3; do
        run_scan 1
      done
    fi
    ;;
  *)
    echo "Usage: $0 watch | scan | open [path_or_dev] | eject [dev]" >&2
    exit 2
    ;;
esac
