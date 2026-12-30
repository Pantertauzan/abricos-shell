#!/usr/bin/env bash
# Print key file and directory paths for Abricos Shell (mango_stacking).
# Usage: files.sh [variant] [shell_dir] [cfg_file]

set -euo pipefail

variant="${1:-mango_stacking}"
case "$variant" in
  wayfire|mango|mango_stacking) ;;
  *)
    printf 'Unknown variant: %s (expected wayfire, mango, or mango_stacking)\n' "$variant" >&2
    exit 2
    ;;
esac

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
xdg_cfg="${XDG_CONFIG_HOME:-$HOME/.config}"
shell_dir="${2:-$(cd "$script_dir/.." && pwd)}"
cfg_file="${3:-${ABRICOS_CONFIG:-$xdg_cfg/abricos/$variant/config.json}}"

[[ "$shell_dir" != "/" ]] && shell_dir="${shell_dir%/}"

cli_name="abricos-$variant"
cli_bin="$(command -v "$cli_name" 2>/dev/null || printf '/usr/local/bin/%s' "$cli_name")"
disp_bin="$(command -v abricos 2>/dev/null || printf '/usr/local/bin/abricos')"

row() {
  printf '%-20s %s\n' "$1" "$2"
}

row "Shell dir:" "$shell_dir"
row "User config:" "$cfg_file"
if [[ "$variant" == "wayfire" ]]; then
  row "Wayfire config:" "$xdg_cfg/wayfire/wayfire.ini"
  row "Portal config:" "$xdg_cfg/xdg-desktop-portal/wayfire-portals.conf"
elif [[ "$variant" == "mango_stacking" ]]; then
  row "Mango config:" "$xdg_cfg/mango_conf/config.conf"
  row "Mango shell config:" "$xdg_cfg/mango_conf/cfg/abricos-quickshell.conf"
  row "Mango theme config:" "$xdg_cfg/mango_conf/cfg/abricos-theme.conf"
  row "Portal config:" "$xdg_cfg/xdg-desktop-portal/mango-portals.conf"
else
  row "Mango config:" "$xdg_cfg/mango/config.conf"
  row "Mango shell config:" "$xdg_cfg/mango/cfg/abricos-quickshell.conf"
  row "Mango theme config:" "$xdg_cfg/mango/cfg/abricos-theme.conf"
  row "Portal config:" "$xdg_cfg/xdg-desktop-portal/mango-portals.conf"
fi
row "Launcher CLI:" "$cli_bin"
row "Shared dispatcher:" "$disp_bin"
row "Greeter shell:" "/usr/share/abricos-greeter"
row "Greeter config:" "/etc/abricos-greeter"
row "Greeter greetd:" "/etc/greetd/config.toml"
row "Greeter theme:" "/var/lib/abricos-greeter/theme.json"
row "Greeter wallpaper:" "/var/lib/abricos-greeter/wallpaper.img"
