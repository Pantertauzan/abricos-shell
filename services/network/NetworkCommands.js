.pragma library

// Pure command builders & output parsers for NetworkService.
// Auto-detects NetworkManager (nmcli), iwd (iwctl), standalone wpa_supplicant (wpa_cli),
// and ConnMan (connmanctl), reporting daemon binary/unit paths and wpa control directory.

var detectCmd = ["sh", "-c",
    "PATH=\"$PATH:/usr/sbin:/sbin:/usr/lib/iwd:/usr/libexec\"; export PATH; " +
    "nm=0; iwd=0; wpa=0; connman=0; netd=0; dhcp=0; nm_iwd=0; wdev=''; wpa_dir=''; " +
    "nm_path=''; iwd_path=''; wpa_path=''; conn_path=''; " +
    "for i in /sys/class/net/*; do " +
    "  [ -d \"$i/wireless\" ] || [ -e \"$i/phy80211\" ] || continue; " +
    "  d=\"${i##*/}\"; [ -z \"$wdev\" ] && wdev=\"$d\"; " +
    "  read -r st < \"$i/operstate\" 2>/dev/null || st=''; " +
    "  if [ \"$st\" = up ]; then wdev=\"$d\"; break; fi; " +
    "done; " +
    "for d in /run/wpa_supplicant /var/run/wpa_supplicant; do " +
    "  if [ -d \"$d\" ]; then wpa_dir=\"$d\"; break; fi; " +
    "done; " +
    "nm_path=$(command -v NetworkManager 2>/dev/null || command -v nmcli 2>/dev/null || true); " +
    "for c in /usr/lib/iwd/iwd /usr/libexec/iwd /usr/sbin/iwd; do [ -x \"$c\" ] && { iwd_path=\"$c\"; break; }; done; " +
    "[ -z \"$iwd_path\" ] && iwd_path=$(command -v iwd 2>/dev/null || command -v iwctl 2>/dev/null || true); " +
    "wpa_path=$(command -v wpa_supplicant 2>/dev/null || command -v wpa_cli 2>/dev/null || true); " +
    "conn_path=$(command -v connmand 2>/dev/null || command -v connmanctl 2>/dev/null || true); " +
    "if command -v nmcli >/dev/null 2>&1 && [ \"$(nmcli -t -f RUNNING general 2>/dev/null)\" = running ]; then " +
    "  nm=1; " +
    "  grep -Eiq '^[[:space:]]*wifi\\.backend[[:space:]]*=[[:space:]]*iwd([[:space:]]|$)' " +
    "    /etc/NetworkManager/NetworkManager.conf /etc/NetworkManager/conf.d/*.conf 2>/dev/null && nm_iwd=1; " +
    "fi; " +
    "if [ \"$nm\" = 0 ] && [ -d /run/systemd/system ] && command -v systemctl >/dev/null 2>&1; then " +
    "  systemctl is-active --quiet NetworkManager 2>/dev/null && nm=1; " +
    "fi; " +
    "if command -v iwctl >/dev/null 2>&1; then " +
    "  if [ -d /run/systemd/system ] && command -v systemctl >/dev/null 2>&1; then " +
    "    systemctl is-active --quiet iwd 2>/dev/null && iwd=1; " +
    "  elif command -v pgrep >/dev/null 2>&1 && pgrep -x iwd >/dev/null 2>&1; then iwd=1; " +
    "  else iwctl device list >/dev/null 2>&1 && iwd=1; fi; " +
    "fi; " +
    "if [ -d /run/systemd/system ] && command -v systemctl >/dev/null 2>&1; then " +
    "  if systemctl is-active --quiet wpa_supplicant 2>/dev/null " +
    "     || { [ -n \"$wdev\" ] && systemctl is-active --quiet \"wpa_supplicant@$wdev\" 2>/dev/null; }; then " +
    "    wpa=1; " +
    "  fi; " +
    "  systemctl is-active --quiet connman 2>/dev/null && connman=1; " +
    "  systemctl is-active --quiet systemd-networkd 2>/dev/null && netd=1; " +
    "  systemctl is-active --quiet dhcpcd 2>/dev/null && dhcp=1; " +
    "fi; " +
    "if [ \"$wpa\" = 0 ] && [ \"$nm\" = 0 ] && [ -n \"$wdev\" ] && command -v wpa_cli >/dev/null 2>&1; then " +
    "  if [ -n \"$wpa_dir\" ]; then wpa_cli -p \"$wpa_dir\" -i \"$wdev\" status >/dev/null 2>&1 && wpa=1; " +
    "  else wpa_cli -i \"$wdev\" status >/dev/null 2>&1 && wpa=1; fi; " +
    "fi; " +
    "if [ \"$wpa\" = 0 ] && [ \"$nm\" = 0 ] && command -v pgrep >/dev/null 2>&1 && pgrep -x wpa_supplicant >/dev/null 2>&1; then wpa=1; fi; " +
    "if [ \"$connman\" = 0 ] && command -v pgrep >/dev/null 2>&1 && pgrep -x connmand >/dev/null 2>&1; then connman=1; fi; " +
    "daemon_path=''; " +
    "if [ \"$nm\" = 1 ]; then daemon_path=\"$nm_path\"; " +
    "elif [ \"$iwd\" = 1 ]; then daemon_path=\"$iwd_path\"; " +
    "elif [ \"$wpa\" = 1 ]; then daemon_path=\"$wpa_path\"; " +
    "elif [ \"$connman\" = 1 ]; then daemon_path=\"$conn_path\"; fi; " +
    "printf 'nm=%d\\niwd=%d\\nwpa=%d\\nconnman=%d\\nnetd=%d\\ndhcp=%d\\nnm_iwd=%d\\nwdev=%s\\nwpa_dir=%s\\ndaemon_path=%s\\n' " +
    "  \"$nm\" \"$iwd\" \"$wpa\" \"$connman\" \"$netd\" \"$dhcp\" \"$nm_iwd\" \"$wdev\" \"$wpa_dir\" \"$daemon_path\""
];

function stripAnsi(s) {
    return String(s || "").replace(/\u001b\[[0-9;?]*[ -/]*[@-~]/g, "");
}

function parseDetect(text) {
    var kv = {};
    var lines = String(text || "").split("\n");
    for (var i = 0; i < lines.length; i++) {
        var eq = lines[i].indexOf("=");
        if (eq > 0)
            kv[lines[i].slice(0, eq).trim()] = lines[i].slice(eq + 1).trim();
    }
    var nm = kv.nm === "1";
    var iwd = kv.iwd === "1";
    var wpa = kv.wpa === "1";
    var connman = kv.connman === "1";
    var netd = kv.netd === "1";
    var dhcp = kv.dhcp === "1";
    var nmIwd = kv.nm_iwd === "1";
    var wdev = kv.wdev || "";
    var wpaDir = kv.wpa_dir || "";
    var daemonPath = kv.daemon_path || "";

    var conflict = "";
    if (nm && iwd && !nmIwd)
        conflict = "NetworkManager and iwd are both active — disable one (or configure wifi.backend=iwd) to prevent Wi-Fi drops.";
    else if (!nm && iwd && wpa)
        conflict = "iwd and wpa_supplicant are both active — disable one to prevent Wi-Fi conflicts.";
    else if (nm && dhcp)
        conflict = "NetworkManager and dhcpcd are both active — disable one to prevent DHCP conflicts.";

    var backend = "none";
    var label = "No Wi-Fi daemon";
    var suffix = netd ? " + systemd-networkd" : (dhcp ? " + dhcpcd" : "");
    if (nm) {
        backend = "nm";
        label = nmIwd ? "NetworkManager (iwd)" : "NetworkManager";
    } else if (iwd) {
        backend = "iwd";
        label = "iwd" + suffix;
    } else if (wpa && wdev !== "") {
        backend = "wpa";
        label = "wpa_supplicant" + suffix;
    } else if (connman) {
        backend = "connman";
        label = "ConnMan" + suffix;
    } else if (netd) {
        label = "systemd-networkd (no Wi-Fi daemon)";
    } else if (dhcp) {
        label = "dhcpcd (no Wi-Fi daemon)";
    }
    return {
        backend: backend,
        backendLabel: label,
        wifiDevice: wdev,
        wpaCtrlDir: wpaDir,
        daemonPath: daemonPath,
        conflict: conflict
    };
}

function _wpaPrefix(wpaDir, dev) {
    return wpaDir ? ["wpa_cli", "-p", wpaDir, "-i", dev] : ["wpa_cli", "-i", dev];
}

function radioCmd(backend, dev, wpaDir) {
    if (backend === "nm")
        return ["nmcli", "-t", "-f", "WIFI", "radio"];
    if (backend === "iwd" && dev)
        return ["iwctl", "device", dev, "show"];
    if (backend === "wpa" && dev)
        return _wpaPrefix(wpaDir, dev).concat(["status"]);
    if (backend === "connman")
        return ["connmanctl", "technologies"];
    return [];
}

function listCmd(backend, dev, autoRescan, wpaDir) {
    if (backend === "nm")
        return ["nmcli", "-t", "-f", "ACTIVE,SSID,SIGNAL,SECURITY", "device", "wifi", "list",
                "--rescan", autoRescan ? "auto" : "no"];
    if (backend === "iwd" && dev)
        return ["iwctl", "station", dev, "get-networks", "rssi-dbms"];
    if (backend === "wpa" && dev)
        return ["sh", "-c",
            "p=''; if [ -n \"$2\" ]; then p=\"-p $2\"; fi; "
            + "cur=$(wpa_cli $p -i \"$1\" status 2>/dev/null | sed -n 's/^ssid=//p'); "
            + "printf 'ACTIVE_SSID=%s\\n' \"$cur\"; "
            + "wpa_cli $p -i \"$1\" scan_results 2>/dev/null", "sh", dev, wpaDir || ""];
    if (backend === "connman")
        return ["connmanctl", "services"];
    return [];
}

function setWifiCmd(backend, dev, on, wpaDir) {
    if (backend === "nm")
        return ["nmcli", "radio", "wifi", on ? "on" : "off"];
    if (backend === "iwd" && dev) {
        if (on) {
            return ["sh", "-c",
                "(command -v rfkill >/dev/null 2>&1 && rfkill unblock wifi 2>/dev/null || true); "
                + "adp=$(iwctl device \"$1\" show 2>/dev/null | awk '$1==\"Adapter\"{print $2; exit}'); "
                + "[ -n \"$adp\" ] && iwctl adapter \"$adp\" set-property Powered on 2>/dev/null || true; "
                + "iwctl device \"$1\" set-property Powered on", "sh", dev];
        }
        return ["iwctl", "device", dev, "set-property", "Powered", "off"];
    }
    if (backend === "wpa" && dev)
        return _wpaPrefix(wpaDir, dev).concat([on ? "reassociate" : "disconnect"]);
    if (backend === "connman")
        return ["connmanctl", on ? "enable" : "disable", "wifi"];
    return [];
}

function scanCmd(backend, dev, wpaDir) {
    if (backend === "nm")
        return ["sh", "-c",
            "if [ -n \"$1\" ]; then nmcli device wifi rescan ifname \"$1\" >/dev/null 2>&1 || nmcli device wifi rescan >/dev/null 2>&1 || true; "
            + "else nmcli device wifi rescan >/dev/null 2>&1 || true; fi", "sh", dev || ""];
    if (backend === "iwd" && dev)
        return ["sh", "-c", "iwctl station \"$1\" scan >/dev/null 2>&1 || true", "sh", dev];
    if (backend === "wpa" && dev)
        return ["sh", "-c",
            "if [ -n \"$2\" ]; then wpa_cli -p \"$2\" -i \"$1\" scan >/dev/null 2>&1 || true; "
            + "else wpa_cli -i \"$1\" scan >/dev/null 2>&1 || true; fi", "sh", dev, wpaDir || ""];
    if (backend === "connman")
        return ["sh", "-c", "connmanctl scan wifi >/dev/null 2>&1 || true"];
    return [];
}

function connectCmd(backend, dev, ssid, wpaDir) {
    if (backend === "nm")
        return dev ? ["nmcli", "device", "wifi", "connect", ssid, "ifname", dev]
                   : ["nmcli", "device", "wifi", "connect", ssid];
    if (backend === "iwd" && dev)
        return ["iwctl", "station", dev, "connect", ssid];
    if (backend === "wpa" && dev)
        return ["sh", "-c",
            "p=''; if [ -n \"$3\" ]; then p=\"-p $3\"; fi; "
            + "id=$(wpa_cli $p -i \"$1\" list_networks 2>/dev/null | awk -F '\\t' -v s=\"$2\" 'NR>1 && $2==s {print $1; exit}'); "
            + "if [ -n \"$id\" ]; then wpa_cli $p -i \"$1\" select_network \"$id\" >/dev/null; else exit 1; fi",
            "sh", dev, ssid, wpaDir || ""];
    return [];
}

function disconnectCmd(backend, dev, ssid, wpaDir) {
    if (backend === "nm")
        return dev ? ["nmcli", "device", "disconnect", dev]
                   : ["nmcli", "connection", "down", "id", ssid];
    if (backend === "iwd" && dev)
        return ["iwctl", "station", dev, "disconnect"];
    if (backend === "wpa" && dev)
        return _wpaPrefix(wpaDir, dev).concat(["disconnect"]);
    if (backend === "connman")
        return ["sh", "-c",
            "svc=$(connmanctl services 2>/dev/null | awk '/^[*][AO][[:space:]]+.*wifi_/ { print $NF; exit }'); "
            + "[ -n \"$svc\" ] && connmanctl disconnect \"$svc\""];
    return [];
}

function parseRadio(backend, text) {
    var s = stripAnsi(text).trim();
    if (backend === "nm") {
        if (s === "enabled") return true;
        if (s === "disabled" || s === "missing") return false;
        return null;
    }
    if (backend === "iwd") {
        var m = /\bPowered\s+(on|off)\b/i.exec(s);
        return m ? (m[1].toLowerCase() === "on") : null;
    }
    if (backend === "wpa") {
        var wm = /^wpa_state=([A-Z0-9_]+)/m.exec(s);
        if (!wm) return null;
        return wm[1] !== "INTERFACE_DISABLED";
    }
    if (backend === "connman") {
        var block = /\/net\/connman\/technology\/wifi([\s\S]*?)(?=\/net\/connman\/technology\/|$)/i.exec(s);
        if (!block) return false;
        var pm = /\bPowered\s*=\s*(True|False)/i.exec(block[1]);
        return pm ? (pm[1].toLowerCase() === "true") : null;
    }
    return null;
}

function splitTerse(line) {
    return line.replace(/\\\\/g, "\u0001").replace(/\\:/g, "\u0002").split(":")
               .map(function(s) { return s.replace(/\u0002/g, ":").replace(/\u0001/g, "\\"); });
}

function dbmToPct(dbm) {
    var n = Number(dbm);
    if (!isFinite(n)) return 0;
    if (n < -200) n = n / 100;
    return Math.max(0, Math.min(100, Math.round((n + 90) * 2)));
}

function sorted(list) {
    return list.slice().sort(function(a, b) {
        return (b.active - a.active) || (b.strength - a.strength);
    });
}

function mergeBest(best, e) {
    var p = Object.prototype.hasOwnProperty.call(best, e.ssid) ? best[e.ssid] : null;
    if (!p) {
        best[e.ssid] = e;
    } else {
        var pick = e.strength > p.strength ? e : p;
        best[e.ssid] = { ssid: pick.ssid, strength: pick.strength, secure: pick.secure, active: e.active || p.active };
    }
}

function parseNmList(text) {
    var best = {};
    var lines = String(text || "").split("\n");
    for (var i = 0; i < lines.length; i++) {
        var f = splitTerse(lines[i].replace(/\r$/, ""));
        if (f.length < 4 || f[1] === "") continue;
        var sec = f[3].trim();
        mergeBest(best, {
            ssid: f[1],
            strength: Math.max(0, Math.min(100, parseInt(f[2], 10) || 0)),
            secure: sec !== "" && sec !== "--",
            active: f[0] === "yes"
        });
    }
    return sorted(Object.keys(best).map(function(k) { return best[k]; }));
}

function parseIwdList(text) {
    var best = {};
    var lines = stripAnsi(text).split("\n");
    for (var i = 0; i < lines.length; i++) {
        var raw = lines[i].replace(/\r$/, "");
        var trimmed = raw.trim();
        if (!trimmed || /^[\s-]+$/.test(raw)
                || /^Available networks\s*$/i.test(trimmed)
                || /^Network name\s+Security\s+Signal\s*$/i.test(trimmed))
            continue;
        var active = /^\s*>/.test(raw);
        var clean = raw.replace(/^\s*>\s*/, "").trim();
        var m = /^(.+?)\s+([A-Za-z0-9_.-]+)\s+(-?\d+(?:\s*dBm)?|\*+)\s*$/i.exec(clean);
        if (!m) continue;
        var ssid = m[1].trim();
        if (!ssid) continue;
        var sec = m[2].toLowerCase();
        var sigRaw = m[3].trim();
        var strength = sigRaw.indexOf("*") >= 0 ? Math.min(100, sigRaw.length * 25)
                                                : dbmToPct(parseInt(sigRaw, 10));
        mergeBest(best, { ssid: ssid, strength: strength, secure: sec !== "open", active: active });
    }
    return sorted(Object.keys(best).map(function(k) { return best[k]; }));
}

function parseWpaList(text) {
    var best = {};
    var activeSsid = "";
    var lines = stripAnsi(text).split("\n");
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i].replace(/\r$/, "");
        if (line.indexOf("ACTIVE_SSID=") === 0) {
            activeSsid = line.slice(12).trim();
            continue;
        }
        if (!line || /^bssid\s*\//i.test(line) || /^Selected interface/i.test(line))
            continue;
        var p = line.split("\t");
        if (p.length < 5) continue;
        var ssid = p.slice(4).join("\t").trim();
        if (!ssid || ssid.indexOf("\\x00") === 0) continue;
        var flags = p[3] || "";
        var secure = /\[(WPA|RSN|SAE|WEP)/i.test(flags);
        mergeBest(best, {
            ssid: ssid,
            strength: dbmToPct(parseInt(p[2], 10)),
            secure: secure,
            active: activeSsid !== "" && ssid === activeSsid
        });
    }
    return sorted(Object.keys(best).map(function(k) { return best[k]; }));
}

function parseConnmanList(text) {
    var best = {};
    var lines = stripAnsi(text).split("\n");
    for (var i = 0; i < lines.length; i++) {
        var raw = lines[i].replace(/\r$/, "");
        var m = /^([*AO ]{3})\s+(.+?)\s+(wifi_[A-Za-z0-9_]+)\s*$/.exec(raw);
        if (!m) continue;
        var flags = m[1];
        var ssid = m[2].trim();
        var svc = m[3];
        if (!ssid) continue;
        var secure = !/_none$/i.test(svc);
        var active = flags.indexOf("O") >= 0 || flags.indexOf("R") >= 0 || flags.charAt(0) === "*";
        mergeBest(best, {
            ssid: ssid,
            strength: active ? 85 : 65,
            secure: secure,
            active: active
        });
    }
    return sorted(Object.keys(best).map(function(k) { return best[k]; }));
}

function parseList(backend, text) {
    if (backend === "nm") return parseNmList(text);
    if (backend === "iwd") return parseIwdList(text);
    if (backend === "wpa") return parseWpaList(text);
    if (backend === "connman") return parseConnmanList(text);
    return [];
}
