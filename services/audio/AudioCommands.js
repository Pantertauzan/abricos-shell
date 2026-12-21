.pragma library

// CLI command builders + parsers for the audio backends (default endpoints + per-app streams).
//   backend: "pipewire" (wpctl, WirePlumber) | "pulseaudio" (pactl; also works on pipewire-pulse)
//   kind:    "sink" (default output / playback streams) | "source" (default input / mic capture streams)

// Prints installed backends in live preference order (native PulseAudio or broken wpctl -> pulseaudio first).
var detectCommand = ["sh", "-c",
    "run() { if command -v timeout >/dev/null 2>&1; then timeout 1 \"$@\"; else \"$@\"; fi; }; "
    + "has_pw=0; has_pa=0; pw_ok=0; pa_ok=0; pa_native=0; "
    + "command -v wpctl >/dev/null 2>&1 && has_pw=1; "
    + "command -v pactl >/dev/null 2>&1 && has_pa=1; "
    + "if [ \"$has_pa\" = 1 ]; then "
    +   "info=$(run pactl info 2>/dev/null); "
    +   "if [ -n \"$info\" ]; then pa_ok=1; case \"$info\" in *[Pp]ipe[Ww]ire*) ;; *) pa_native=1 ;; esac; fi; "
    + "fi; "
    + "if [ \"$has_pw\" = 1 ] && [ \"$pa_native\" = 0 ]; then "
    +   "case \"$(run wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null)\" in *Volume:*) pw_ok=1 ;; esac; "
    + "fi; "
    + "if [ \"$pa_native\" = 1 ] || { [ \"$pa_ok\" = 1 ] && [ \"$pw_ok\" = 0 ]; }; then "
    +   "[ \"$has_pa\" = 1 ] && echo pulseaudio; [ \"$has_pw\" = 1 ] && echo pipewire; "
    + "else "
    +   "[ \"$has_pw\" = 1 ] && echo pipewire; [ \"$has_pa\" = 1 ] && echo pulseaudio; "
    + "fi; true"];

var labels = {
    "pipewire": "PipeWire (wpctl)",
    "pulseaudio": "PulseAudio (pactl)",
    "none": "None"
};

function target(backend, kind) {
    if (backend === "pipewire")
        return kind === "source" ? "@DEFAULT_AUDIO_SOURCE@" : "@DEFAULT_AUDIO_SINK@";
    return kind === "source" ? "@DEFAULT_SOURCE@" : "@DEFAULT_SINK@";
}

function getState(backend, kind) {
    const t = target(backend, kind);
    if (backend === "pipewire")
        return ["wpctl", "get-volume", t];
    return ["sh", "-c", "pactl get-" + kind + "-volume " + t + " && pactl get-" + kind + "-mute " + t];
}

// -> { volume: 0..1, muted: bool } or null when the output is not understood.
function parseState(backend, text) {
    const s = String(text || "");
    if (backend === "pipewire") {
        const m = /Volume:\s*([0-9]+(?:[.,][0-9]+)?|\.[0-9]+)/.exec(s);
        return m ? { volume: parseFloat(m[1].replace(",", ".")), muted: s.indexOf("[MUTED]") >= 0 } : null;
    }
    const v = /\/\s*(\d+)%/.exec(s);
    return v ? { volume: parseInt(v[1], 10) / 100, muted: /Mute:\s*yes/i.test(s) } : null;
}

function getName(backend, kind) {
    if (backend === "pipewire")
        return ["wpctl", "inspect", target(backend, kind)];
    return ["sh", "-c",
        "D=$(pactl get-default-" + kind + "); export D; pactl list " + kind + "s | "
        + "awk '$1==\"Name:\"{f=($2==ENVIRON[\"D\"])} "
        + "f && $1==\"Description:\"{sub(/^[ \\t]*Description:[ \\t]*/,\"\"); print; exit}'"];
}

function parseName(backend, text) {
    const s = String(text || "");
    if (backend === "pipewire") {
        const keys = ["node.description", "device.description", "node.nick", "media.name", "node.name"];
        for (const k of keys) {
            const re = new RegExp("(?:^|[\\s*])" + k.replace(/\./g, "\\.") + "\\s*=\\s*\"?([^\"\\r\\n]+?)\"?\\s*$", "m");
            const m = re.exec(s);
            if (m && m[1].trim() !== "")
                return m[1].trim();
        }
        return "";
    }
    return s.split("\n")[0].trim();
}

function setVolume(backend, kind, v) {
    const t = target(backend, kind);
    if (backend === "pipewire")
        return ["wpctl", "set-volume", "-l", "1.0", t, v.toFixed(3)];
    return ["pactl", "set-" + kind + "-volume", t, Math.round(v * 100) + "%"];
}

function setMuted(backend, kind, muted) {
    const t = target(backend, kind);
    if (backend === "pipewire")
        return ["wpctl", "set-mute", t, muted ? "1" : "0"];
    return ["pactl", "set-" + kind + "-mute", t, muted ? "1" : "0"];
}

function listDevices(backend, kind) {
    if (backend === "pipewire")
        return ["wpctl", "status"];
    return ["sh", "-c",
        "D=$(pactl get-default-" + kind + "); export D; pactl list " + kind + "s | "
        + "awk '/^(Sink|Source) #/{id=\"\"; next} "
        + "$1==\"Name:\"{id=$2; next} "
        + "$1==\"Description:\"{sub(/^[ \\t]*Description:[ \\t]*/,\"\"); "
        + "if (id!=\"\" && id !~ /\\.monitor$/) printf \"%d\\t%s\\t%s\\n\", (id==ENVIRON[\"D\"]), id, $0; id=\"\"}'"];
}

// -> [{ id: string, name: string, active: bool }]
function parseDevices(backend, kind, text) {
    const out = [];
    const lines = String(text || "").split("\n");
    if (backend === "pipewire") {
        const want = kind === "source" ? "Sources" : "Sinks";
        const filterTag = kind === "source" ? "[Audio/Source]" : "[Audio/Sink]";
        let inAudio = false, section = "";
        for (const raw of lines) {
            const line = raw.replace(/\r$/, "");
            if (/^\s*Audio\s*$/.test(line)) { inAudio = true; section = ""; continue; }
            if (inAudio && /^[A-Z]/.test(line)) { inAudio = false; section = ""; continue; }
            if (!inAudio) continue;
            const hdr = /^[\s│|?]*[├└+|\\?][─?-]+\s*([A-Za-z][A-Za-z ]*?):\s*$/.exec(line);
            if (hdr) { section = hdr[1].trim(); continue; }
            if (section !== want && section !== "Filters") continue;
            const m = /^[\s│|?]*(\*)?\s*(\d+)\.\s+(.+?)\s*$/.exec(line);
            if (!m) continue;
            let name = m[3].replace(/\s*\[vol:[^\]]*\]/g, "").trim();
            if (section === "Filters") {
                if (name.indexOf(filterTag) < 0) continue;
                name = name.replace(filterTag, "").trim();
            }
            if (name !== "")
                out.push({ id: m[2], name: name, active: m[1] === "*" });
        }
        return out;
    }
    for (const raw of lines) {
        const line = raw.replace(/\r$/, "");
        if (line === "") continue;
        const p = line.split("\t");
        if (p.length >= 3 && p[1] !== "")
            out.push({ id: p[1], name: p.slice(2).join("\t").trim(), active: p[0] === "1" });
    }
    return out;
}

function setDefault(backend, kind, id) {
    if (backend === "pipewire")
        return ["wpctl", "set-default", String(id)];
    return ["pactl", "set-default-" + kind, String(id)];
}

function deviceSig(list) {
    return list.map(d => d.id + "\u0001" + d.name + "\u0001" + (d.active ? "1" : "0")).join("\u0002");
}

// ── Per-application / per-instance audio streams ─────────────────────────
// Prefer pactl whenever available (gives application.name + icon_name on both PulseAudio and pipewire-pulse);
// fall back to pure wpctl status + wpctl get-volume when only WirePlumber is installed.
function pickStreamBackend(backend, availableBackends) {
    if (backend === "none")
        return "none";
    const list = Array.isArray(availableBackends) ? availableBackends : [];
    if (list.indexOf("pulseaudio") >= 0)
        return "pulseaudio";
    return backend;
}

function listStreams(streamBackend, kind) {
    if (streamBackend === "pulseaudio")
        return ["pactl", "list", kind === "source" ? "source-outputs" : "sink-inputs"];
    const wantDir = kind === "source" ? "source" : "sink";
    return ["sh", "-c",
        "wpctl status | awk '"
        + "/^[ \\t]*Audio[ \\t]*$/{a=1; next} a && /^[A-Z]/{a=0} !a{next} "
        + "/Streams:/{s=1; next} s && /^[^0-9]*:[ \\t]*$/{s=0} !s{next} "
        + "$0 !~ /[<>]/ && match($0, /[0-9]+\\.[ \\t]+/) { "
        +   "if (id != \"\" && dir != \"\") print id \"\\t\" dir \"\\t\" name; "
        +   "id = substr($0, RSTART, RLENGTH); sub(/\\.[ \\t]+$/, \"\", id); "
        +   "name = substr($0, RSTART + RLENGTH); sub(/[ \\t]+$/, \"\", name); "
        +   "dir = \"\"; next "
        + "} "
        + "id != \"\" && / > / { if (dir == \"\") dir = \"sink\" } "
        + "id != \"\" && / < / && $0 !~ /:monitor_/ { dir = \"source\" } "
        + "END { if (id != \"\" && dir != \"\") print id \"\\t\" dir \"\\t\" name }' | "
        + "while IFS=\"$(printf '\\t')\" read -r id dir name; do "
        +   "[ \"$dir\" = \"" + wantDir + "\" ] || continue; "
        +   "v=$(wpctl get-volume \"$id\" 2>/dev/null || true); "
        +   "printf '%s\\t%s\\t%s\\n' \"$id\" \"$v\" \"$name\"; "
        + "done"];
}

function _prettifyBinary(bin) {
    const base = String(bin || "").split("/").pop().trim();
    if (base === "")
        return "";
    return base.charAt(0).toUpperCase() + base.slice(1);
}

function _parsePactlStreams(kind, text) {
    const out = [];
    const lines = String(text || "").split("\n");
    let cur = null;
    const flush = () => {
        if (!cur || cur.id === "")
            return;
        const p = cur.props;
        const mediaName = (p["media.name"] || "").trim();
        const role = (p["media.role"] || "").trim().toLowerCase();
        const bin = (p["application.process.binary"] || "").split("/").pop().trim();
        const appId = (p["application.id"] || p["pipewire.access.portal.app_id"] || "").trim();
        const rawApp = (p["application.name"] || "").trim();
        const nodeName = (p["node.name"] || "").trim();

        if (role === "event")
            return;
        if (kind === "source") {
            if (p["stream.monitor"] === "true" || /^peak[-_ ]?detect$/i.test(mediaName))
                return;
            if (appId === "org.PulseAudio.pavucontrol")
                return;
            if (/^cava$/i.test(rawApp) || /^cava$/i.test(bin) || /^cava$/i.test(nodeName))
                return;
        }
        let name = rawApp;
        if (name === "" || /^webrtc/i.test(name) || /^speech-dispatcher/i.test(name))
            name = _prettifyBinary(bin) || rawApp;
        if (name === "")
            name = mediaName || _prettifyBinary(bin) || nodeName || ("Stream #" + cur.id);

        const icon = (p["application.icon_name"] || appId || bin.toLowerCase()
            || name.toLowerCase().replace(/\s+/g, "-")).trim();
        out.push({
            id: cur.id,
            name: name,
            icon: icon,
            volume: Math.max(0, Math.min(1, cur.volume)),
            muted: cur.muted
        });
    };

    for (const raw of lines) {
        const line = raw.replace(/\r$/, "");
        const hdr = /^(?:Sink Input|Source Output)\s+#(\d+)\s*$/.exec(line);
        if (hdr) {
            flush();
            cur = { id: hdr[1], volume: 1.0, hasVol: false, muted: false, props: {} };
            continue;
        }
        if (!cur)
            continue;
        const muteM = /^\s*Mute:\s*(yes|no|true|false|1|0)\s*$/i.exec(line);
        if (muteM) {
            const v = muteM[1].toLowerCase();
            cur.muted = (v === "yes" || v === "true" || v === "1");
            continue;
        }
        if (!cur.hasVol && /^\s*Volume:/i.test(line)) {
            const vm = /\/\s*(\d+)%/.exec(line);
            if (vm) {
                cur.volume = parseInt(vm[1], 10) / 100;
                cur.hasVol = true;
            }
            continue;
        }
        const pm = /^\s*([A-Za-z0-9_.-]+)\s*=\s*"(.*)"\s*$/.exec(line);
        if (pm)
            cur.props[pm[1]] = pm[2];
    }
    flush();
    return out;
}

// -> [{ id: string, name: string, icon: string, volume: 0..1, muted: bool }]
function parseStreams(streamBackend, kind, text) {
    if (streamBackend === "pulseaudio")
        return _parsePactlStreams(kind, text);
    const out = [];
    for (const raw of String(text || "").split("\n")) {
        const line = raw.replace(/\r$/, "");
        if (line === "")
            continue;
        const p = line.split("\t");
        if (p.length < 3 || p[0] === "")
            continue;
        const name = p.slice(2).join("\t").replace(/\s*\[vol:[^\]]*\]/g, "").trim();
        if (kind === "source" && /^cava$/i.test(name))
            continue;
        const st = parseState("pipewire", p[1]) || { volume: 1.0, muted: false };
        const label = name || ("Stream #" + p[0]);
        out.push({
            id: p[0],
            name: label,
            icon: label.toLowerCase().replace(/\s+/g, "-"),
            volume: Math.max(0, Math.min(1, st.volume)),
            muted: st.muted
        });
    }
    return out;
}

function setStreamVolume(streamBackend, kind, id, v) {
    const clamped = Math.max(0, Math.min(1, Number(v) || 0));
    if (streamBackend === "pipewire")
        return ["wpctl", "set-volume", "-l", "1.0", String(id), clamped.toFixed(3)];
    const op = kind === "source" ? "set-source-output-volume" : "set-sink-input-volume";
    return ["pactl", op, String(id), Math.round(clamped * 100) + "%"];
}

function setStreamMuted(streamBackend, kind, id, muted) {
    if (streamBackend === "pipewire")
        return ["wpctl", "set-mute", String(id), muted ? "1" : "0"];
    const op = kind === "source" ? "set-source-output-mute" : "set-sink-input-mute";
    return ["pactl", op, String(id), muted ? "1" : "0"];
}

function streamSig(list) {
    return list.map(s => s.id + "\u0001" + s.name + "\u0001" + s.icon + "\u0001"
        + Math.round(s.volume * 100) + "\u0001" + (s.muted ? "1" : "0")).join("\u0002");
}
