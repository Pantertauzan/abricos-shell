.pragma library

// Pure parsing, validation, sorting, and serialization helpers for themes/*.json.

var builtinOrder = [
    "Nord Frost", "Mockup Green",
    "Cupcake", "Stardust", "Black", "White",
    "SOAD", "Cross My Heart", "Californication"
];

var builtins = {
    "Nord Frost": {
        colorIslandBg: "#1E2B52", colorCardBg: "#28396B", colorBadgeFill: "#6E8EF2", colorForeground: "#131B36",
        colorAccent: "#A9C0FF", colorBorder: "#4C64A8", colorText: "#F2F5FF",
        colorUrgent: "#F0646B", colorCapsule: "#152040"
    },
    "Mockup Green": {
        colorIslandBg: "#1F301B", colorCardBg: "#2B4225", colorBadgeFill: "#6EB356", colorForeground: "#132010",
        colorAccent: "#A8D88C", colorBorder: "#4B6E40", colorText: "#F1F7EC",
        colorUrgent: "#E86050", colorCapsule: "#162313"
    },
    "Cupcake": {
        colorIslandBg: "#382028", colorCardBg: "#4C2C37", colorBadgeFill: "#E28FA3", colorForeground: "#241218",
        colorAccent: "#F5B8C6", colorBorder: "#7A4C5B", colorText: "#FCF2F4",
        colorUrgent: "#F25F5C", colorCapsule: "#29161D"
    },
    "Stardust": {
        colorIslandBg: "#163329", colorCardBg: "#1F4537", colorBadgeFill: "#EBA852", colorForeground: "#12261E",
        colorAccent: "#4BE09E", colorBorder: "#3A6E59", colorText: "#F3FBF6",
        colorUrgent: "#EB5E4B", colorCapsule: "#0F241D"
    },
    "Black": {
        colorIslandBg: "#0A0A0A", colorCardBg: "#161616", colorBadgeFill: "#F2F2F2", colorForeground: "#0A0A0A",
        colorAccent: "#FFFFFF", colorBorder: "#333333", colorText: "#F5F5F5",
        colorUrgent: "#F0544F", colorCapsule: "#222222"
    },
    "White": {
        colorIslandBg: "#ECECEC", colorCardBg: "#F8F8F8", colorBadgeFill: "#1E1E1E", colorForeground: "#FFFFFF",
        colorAccent: "#111111", colorBorder: "#C4C4C4", colorText: "#161616",
        colorUrgent: "#D6453D", colorCapsule: "#D4D4D4"
    },
    "SOAD": {
        colorIslandBg: "#0E090A", colorCardBg: "#1B1012", colorBadgeFill: "#D12B2B", colorForeground: "#FFF4F4",
        colorAccent: "#F25C5C", colorBorder: "#5E2528", colorText: "#F7EEEE",
        colorUrgent: "#FF4D4D", colorCapsule: "#150C0E"
    },
    "Cross My Heart": {
        colorIslandBg: "#1F120C", colorCardBg: "#2E1B12", colorBadgeFill: "#F06A24", colorForeground: "#140B07",
        colorAccent: "#F7D694", colorBorder: "#6E3E26", colorText: "#FCF3E6",
        colorUrgent: "#F2493D", colorCapsule: "#170D09"
    },
    "Californication": {
        colorIslandBg: "#0C2538", colorCardBg: "#133650", colorBadgeFill: "#F05A24", colorForeground: "#FFF7F2",
        colorAccent: "#38B6F0", colorBorder: "#2D668C", colorText: "#F0F7FC",
        colorUrgent: "#FF4B3E", colorCapsule: "#081B2A"
    }
};

var builtinWallpapers = {
    "Nord Frost": "assets/wallpapers/blue.png",
    "Mockup Green": "assets/wallpapers/green.png",
    "Cupcake": "assets/wallpapers/cupcake.png",
    "Stardust": "assets/wallpapers/sdc.png",
    "Black": "assets/wallpapers/black.png",
    "White": "assets/wallpapers/white.png",
    "SOAD": "assets/wallpapers/soad.png",
    "Cross My Heart": "assets/wallpapers/cmh.png",
    "Californication": "assets/wallpapers/californication.png"
};

var _hexRe = /^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/;

function _liftHex(hex, amt) {
    var h = String(hex ?? "").replace("#", "");
    if (h.length === 8) h = h.slice(2);
    if (h.length !== 6) return "#3B4252";
    var out = "#";
    for (var i = 0; i < 6; i += 2) {
        var v = Math.min(255, Math.round(parseInt(h.slice(i, i + 2), 16) + 255 * amt));
        out += v.toString(16).padStart(2, "0");
    }
    return out.toUpperCase();
}

function cleanName(raw) {
    return String(raw ?? "").trim().replace(/\s+/g, " ");
}

function slugify(raw) {
    var s = cleanName(raw).toLowerCase()
        .replace(/[^a-z0-9_-]+/g, "-")
        .replace(/-+/g, "-")
        .replace(/^[-_]+|[-_]+$/g, "")
        .slice(0, 64)
        .replace(/[-_]+$/g, "");
    return /^[a-z0-9]/.test(s) ? s : "";
}

function displayNameFromFile(filename) {
    var stem = String(filename ?? "").replace(/\.json$/i, "");
    return stem.replace(/[-_]+/g, " ").trim().replace(/\b[a-z]/g, function(ch) {
        return ch.toUpperCase();
    });
}

function sortNames(list) {
    return list.slice().sort(function(a, b) {
        var ia = builtinOrder.indexOf(a);
        var ib = builtinOrder.indexOf(b);
        if (ia >= 0 && ib >= 0) return ia - ib;
        if (ia >= 0) return -1;
        if (ib >= 0) return 1;
        return a.localeCompare(b, undefined, { sensitivity: "base" });
    });
}

function normalizeTheme(raw, filename, defaults, colorKeys) {
    if (!raw || typeof raw !== "object" || Array.isArray(raw))
        return null;
    var name = cleanName(raw.name) || displayNameFromFile(filename);
    var slug = slugify(String(filename ?? "").replace(/\.json$/i, "")) || slugify(name);
    if (name === "" || slug === "")
        return null;
    var colors = {};
    var validCount = 0;
    for (var i = 0; i < colorKeys.length; i++) {
        var k = colorKeys[i];
        var v = String(raw[k] ?? "").trim();
        if (_hexRe.test(v)) {
            colors[k] = v.toUpperCase();
            validCount++;
        } else {
            colors[k] = String(defaults[k] ?? "#000000").toUpperCase();
        }
    }
    if (validCount === 0)
        return null;
    if (!_hexRe.test(String(raw.colorCardBg ?? "").trim()) && colors.colorIslandBg)
        colors.colorCardBg = _liftHex(colors.colorIslandBg, 0.06);
    var wall = typeof raw.wallpaper === "string" ? raw.wallpaper.trim() : "";
    if (wall === "" && Object.prototype.hasOwnProperty.call(builtinWallpapers, name))
        wall = builtinWallpapers[name];
    return { name: name, slug: slug, file: filename, colors: colors, wallpaper: wall };
}

function parseListOutput(text, defaults, colorKeys) {
    var src = String(text ?? "");
    var re = /^<<<THEME:([^>\r\n]+\.json)>>>\r?$/gm;
    var matches = [];
    var m;
    while ((m = re.exec(src)) !== null) {
        matches.push({ file: m[1], start: m.index + m[0].length, headerStart: m.index });
    }
    var presets = {};
    var slugs = {};
    var wallpapers = {};
    var bySlug = Object.create(null);
    var warnings = [];
    for (var i = 0; i < matches.length; i++) {
        var cur = matches[i];
        var end = i + 1 < matches.length ? matches[i + 1].headerStart : src.length;
        var body = src.slice(cur.start, end).trim();
        if (body === "") continue;
        try {
            var parsed = JSON.parse(body);
            var entry = normalizeTheme(parsed, cur.file, defaults, colorKeys);
            if (!entry) {
                warnings.push("skipped invalid theme: " + cur.file);
                continue;
            }
            if (entry.slug === "abricos-sky" || entry.slug === "abricos-warm")
                continue;
            if (bySlug[entry.slug] && bySlug[entry.slug] !== entry.name) {
                delete presets[bySlug[entry.slug]];
                delete slugs[bySlug[entry.slug]];
                delete wallpapers[bySlug[entry.slug]];
            }
            presets[entry.name] = entry.colors;
            slugs[entry.name] = entry.slug;
            if (entry.wallpaper !== "")
                wallpapers[entry.name] = entry.wallpaper;
            else
                delete wallpapers[entry.name];
            bySlug[entry.slug] = entry.name;
        } catch (err) {
            warnings.push("failed to parse " + cur.file + ": " + err);
        }
    }
    var names = sortNames(Object.keys(presets));
    return { names: names, presets: presets, slugs: slugs, wallpapers: wallpapers, warnings: warnings };
}

function initialState() {
    var presets = {};
    var slugs = {};
    var wallpapers = {};
    for (var i = 0; i < builtinOrder.length; i++) {
        var name = builtinOrder[i];
        presets[name] = Object.assign({}, builtins[name]);
        slugs[name] = slugify(name);
        if (builtinWallpapers[name])
            wallpapers[name] = builtinWallpapers[name];
    }
    return { names: builtinOrder.slice(), presets: presets, slugs: slugs, wallpapers: wallpapers };
}

function serializeTheme(name, colors, colorKeys, wallpaper) {
    var obj = { name: cleanName(name) };
    for (var i = 0; i < colorKeys.length; i++) {
        var k = colorKeys[i];
        obj[k] = String(colors[k] ?? "").trim().toUpperCase();
    }
    var w = typeof wallpaper === "string" ? wallpaper.trim() : "";
    if (w !== "")
        obj.wallpaper = w;
    return JSON.stringify(obj, null, 2);
}

function colorsMatch(a, b, colorKeys) {
    if (!a || !b) return false;
    for (var i = 0; i < colorKeys.length; i++) {
        var k = colorKeys[i];
        if (String(a[k] ?? "").toUpperCase() !== String(b[k] ?? "").toUpperCase())
            return false;
    }
    return true;
}

function findMatchingPreset(currentColors, names, presets, colorKeys) {
    for (var i = 0; i < names.length; i++) {
        if (colorsMatch(currentColors, presets[names[i]], colorKeys))
            return names[i];
    }
    return "";
}

function mergeCustomThemes(baseState, rawCustomList, defaults, colorKeys) {
    var presets = Object.assign({}, baseState.presets || {});
    var slugs = Object.assign({}, baseState.slugs || {});
    var wallpapers = Object.assign({}, baseState.wallpapers || {});
    var bySlug = Object.create(null);
    var baseNames = Object.keys(presets);
    for (var b = 0; b < baseNames.length; b++)
        bySlug[slugs[baseNames[b]] || slugify(baseNames[b])] = baseNames[b];

    var list = Array.isArray(rawCustomList) ? rawCustomList : [];
    for (var i = 0; i < list.length; i++) {
        var entry = normalizeTheme(list[i], "", defaults, colorKeys);
        if (!entry) continue;
        if (bySlug[entry.slug] && bySlug[entry.slug] !== entry.name) {
            delete presets[bySlug[entry.slug]];
            delete slugs[bySlug[entry.slug]];
            delete wallpapers[bySlug[entry.slug]];
        }
        presets[entry.name] = entry.colors;
        slugs[entry.name] = entry.slug;
        if (entry.wallpaper !== "")
            wallpapers[entry.name] = entry.wallpaper;
        else
            delete wallpapers[entry.name];
        bySlug[entry.slug] = entry.name;
    }
    return { names: sortNames(Object.keys(presets)), presets: presets, slugs: slugs, wallpapers: wallpapers };
}

function upsertCustomTheme(rawCustomList, name, colors, colorKeys, wallpaper) {
    var clean = cleanName(name);
    var slug = slugify(clean);
    if (clean === "" || slug === "")
        return null;
    var entry = { name: clean };
    for (var i = 0; i < colorKeys.length; i++) {
        var k = colorKeys[i];
        entry[k] = String(colors[k] ?? "").trim().toUpperCase();
    }
    var w = typeof wallpaper === "string" ? wallpaper.trim() : "";
    if (w !== "")
        entry.wallpaper = w;

    var list = Array.isArray(rawCustomList) ? rawCustomList : [];
    var out = [];
    var replaced = false;
    for (var j = 0; j < list.length; j++) {
        var item = list[j];
        if (!item || typeof item !== "object") continue;
        var itemSlug = slugify(item.name || "");
        if (itemSlug === slug) {
            out.push(entry);
            replaced = true;
        } else {
            out.push(item);
        }
    }
    if (!replaced)
        out.push(entry);
    return out;
}
