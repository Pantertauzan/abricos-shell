pragma Singleton

import Quickshell

// Installed applications (DesktopEntries) for the launcher, Start Menu, and Dock.
Singleton {
    id: root

    readonly property var apps: (DesktopEntries.applications?.values ?? [])
        .filter(e => e && !e.noDisplay && String(e.name ?? "") !== "")
        .sort((a, b) => String(a.name).localeCompare(String(b.name)))

    property var _index: null
    property var _iconCache: ({})
    property int _iconCacheCount: 0
    onAppsChanged: { root._index = null; root._iconCache = ({}); root._iconCacheCount = 0; }

    function releaseCache() {
        if (PopupService.activeId !== "")
            return;
        root._index = null;
        root._iconCache = ({});
        root._iconCacheCount = 0;
    }

    function _ensureIndex() {
        if (root._index !== null)
            return root._index;
        root._index = root.apps.map(e => {
            const name = String(e.name).toLowerCase();
            const extra = [e.genericName, e.comment, e.id].concat(Array.from(e.keywords ?? []))
                              .join(" ").toLowerCase();
            return { e: e, name: name, words: name.split(/[\s\-_.]+/), extra: extra };
        });
        return root._index;
    }

    function search(query, limit) {
        const q = String(query ?? "").trim().toLowerCase();
        const max = limit > 0 ? limit : 60;
        if (q === "")
            return root.apps.slice(0, max);
        const buckets = [[], [], [], []];
        for (const item of root._ensureIndex()) {
            if (item.name.startsWith(q)) buckets[0].push(item.e);
            else if (item.words.some(w => w.startsWith(q))) buckets[1].push(item.e);
            else if (item.name.includes(q)) buckets[2].push(item.e);
            else if (item.extra.includes(q)) buckets[3].push(item.e);
        }
        return buckets[0].concat(buckets[1], buckets[2], buckets[3]).slice(0, max);
    }

    readonly property string _termLauncher:
        'set -f; ' +
        'run(){ t="$1"; shift; ' +
        'if ! command -v "$t" >/dev/null 2>&1; then ' +
        '  case "$t" in *" -e"|*" -x"|*" --"|*" start") exec $t "$@";; *" "*) exec $t -e "$@";; esac; ' +
        'fi; ' +
        'case "${t##*/}" in xdg-terminal-exec) exec "$t" "$@";; wezterm) exec "$t" start -- "$@";; ' +
        'gnome-terminal|kgx|ptyxis) exec "$t" -- "$@";; xfce4-terminal) exec "$t" -x "$@";; ' +
        '*) exec "$t" -e "$@";; esac; }; ' +
        'cfg="$1"; shift; ' +
        'if [ -n "$cfg" ] && [ "$cfg" != "auto" ]; then ' +
        '  if command -v "$cfg" >/dev/null 2>&1 || command -v "${cfg%% *}" >/dev/null 2>&1; then run "$cfg" "$@"; fi; ' +
        'fi; ' +
        'if [ -n "${TERMINAL:-}" ]; then ' +
        '  if command -v "$TERMINAL" >/dev/null 2>&1 || command -v "${TERMINAL%% *}" >/dev/null 2>&1; then run "$TERMINAL" "$@"; fi; ' +
        'fi; ' +
        'for t in xdg-terminal-exec foot kitty ghostty alacritty wezterm rio konsole gnome-terminal kgx ptyxis xfce4-terminal tilix st urxvt xterm; do ' +
        'command -v "$t" >/dev/null 2>&1 && run "$t" "$@"; done'

    function launch(entry) {
        if (!entry) return;
        if (entry.runInTerminal && (entry.command?.length ?? 0) > 0) {
            const cfg = String(ConfigService.options.terminal ?? "").trim();
            Quickshell.execDetached(["sh", "-c", root._termLauncher, "_", cfg].concat(Array.from(entry.command)));
        } else if (typeof entry.execute === "function") {
            entry.execute();
        } else if ((entry.command?.length ?? 0) > 0) {
            Quickshell.execDetached(Array.from(entry.command));
        }
    }

    function iconSource(entry) {
        const name = String(entry?.icon ?? "");
        if (name === "") return "";
        if (name.startsWith("/"))
            return "file://" + name.replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F");
        if (Object.prototype.hasOwnProperty.call(root._iconCache, name))
            return root._iconCache[name];
        if (root._iconCacheCount >= 250) {
            root._iconCache = ({});
            root._iconCacheCount = 0;
        }
        const resolved = Quickshell.iconPath(name, true);
        root._iconCache[name] = resolved;
        root._iconCacheCount += 1;
        return resolved;
    }
}
