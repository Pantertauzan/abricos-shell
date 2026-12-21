.pragma library

// Pure parsing, validation, sorting, and serialization helpers for themes/*.json.

var builtinOrder = [
    "Abricos Sky", "Abricos Warm", "Nord Frost", "Mockup Green",
    "Cupcake", "Stardust", "Black", "White"
];

var builtins = {
    "Abricos Sky": {
        colorIslandBg: "#336B96", colorCardBg: "#265275", colorBadgeFill: "#52B788", colorForeground: "#102333",
        colorAccent: "#8ED1FC", colorBorder: "#669EC7", colorText: "#F2F7FC",
        colorUrgent: "#EF6461", colorCapsule: "#1B3B54"
    },
    "Abricos Warm": {
        colorIslandBg: "#F7EFEA", colorCardBg: "#FCEEE7", colorBadgeFill: "#8F4A3B", colorForeground: "#FFF9F5",
        colorAccent: "#C46D53", colorBorder: "#DFC9BE", colorText: "#4A322C",
        colorUrgent: "#C9443C", colorCapsule: "#E8D5CB"
    },
    "Nord Frost": {
        colorIslandBg: "#2C2E33", colorCardBg: "#393B40", colorBadgeFill: "#7EB3B8", colorForeground: "#222428",
        colorAccent: "#E8DFD5", colorBorder: "#525259", colorText: "#F0EAE1",
        colorUrgent: "#D46B6A", colorCapsule: "#E5DDD2"
    },
    "Mockup Green": {
        colorIslandBg: "#12110E", colorCardBg: "#1D1C17", colorBadgeFill: "#4A9E62", colorForeground: "#14120F",
        colorAccent: "#9ED98A", colorBorder: "#38342B", colorText: "#EFECE2",
        colorUrgent: "#E85D4A", colorCapsule: "#EFECE2"
    },
    "Cupcake": {
        colorIslandBg: "#241B19", colorCardBg: "#332623", colorBadgeFill: "#D4847A", colorForeground: "#1E1614",
        colorAccent: "#E5B594", colorBorder: "#57423D", colorText: "#F2E7DF",
        colorUrgent: "#DE5450", colorCapsule: "#EAD0BE"
    },
    "Stardust": {
        colorIslandBg: "#1E1D18", colorCardBg: "#2B2A22", colorBadgeFill: "#E59B4B", colorForeground: "#1A1713",
        colorAccent: "#E8C67A", colorBorder: "#4A4437", colorText: "#F4EDE0",
        colorUrgent: "#E65A42", colorCapsule: "#F5E5B8"
    },
    "Black": {
        colorIslandBg: "#0E0D0B", colorCardBg: "#1A1815", colorBadgeFill: "#ECE6DC", colorForeground: "#110F0D",
        colorAccent: "#FAF5EC", colorBorder: "#38332C", colorText: "#F5EFE6",
        colorUrgent: "#F0544F", colorCapsule: "#F5EFE6"
    },
    "White": {
        colorIslandBg: "#DFDAD2", colorCardBg: "#ECE8E1", colorBadgeFill: "#2E2A25", colorForeground: "#F6F2EB",
        colorAccent: "#1F1C18", colorBorder: "#ABA397", colorText: "#211E1A",
        colorUrgent: "#D6453D", colorCapsule: "#2E2A25"
    }
};

var builtinWallpapers = {
    "Abricos Sky": "assets/wallpapers/blue.png",
    "Abricos Warm": "assets/wallpapers/cupcake.png",
    "Nord Frost": "assets/wallpapers/blue.png",
    "Mockup Green": "assets/wallpapers/green.png",
    "Cupcake": "assets/wallpapers/cupcake.png",
    "Stardust": "assets/wallpapers/sdc.png",
    "Black": "assets/wallpapers/black.png",
    "White": "assets/wallpapers/white.png"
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
