.pragma library

// Pure math & data helpers for desktop/background widgets (used by WidgetService).

function clamp01(v) {
    var n = Number(v);
    return isFinite(n) ? Math.max(0, Math.min(1, n)) : 0.5;
}

function clampScale(scale, meta) {
    var lo = meta && isFinite(Number(meta.minScale)) ? Number(meta.minScale) : 0.5;
    var hi = meta && isFinite(Number(meta.maxScale)) ? Number(meta.maxScale) : 2.0;
    var def = meta && isFinite(Number(meta.defaultScale)) ? Number(meta.defaultScale) : 1.0;
    var raw = Number(scale);
    var v = isFinite(raw) ? Math.max(lo, Math.min(hi, raw)) : def;
    return Math.round(v * 100) / 100;
}

function toArray(v) {
    if (!v)
        return [];
    if (Array.isArray(v))
        return v;
    if (typeof v === "object" && typeof v.length === "number") {
        var out = [];
        for (var i = 0; i < v.length; i++)
            out.push(v[i]);
        return out;
    }
    return [];
}

function normalizeItem(raw, idx, metaFn) {
    if (!raw || typeof raw !== "object")
        return null;
    var type = String(raw.type || "").trim();
    var m = metaFn(type);
    if (!m)
        return null;
    var id = String(raw.id || "").trim() || (type + "-" + (idx + 1));
    return {
        id: id,
        type: type,
        screen: String(raw.screen || "").trim(),
        x: clamp01(raw.x !== undefined ? raw.x : (m.defaultX !== undefined ? m.defaultX : 0.5)),
        y: clamp01(raw.y !== undefined ? raw.y : (m.defaultY !== undefined ? m.defaultY : 0.14)),
        scale: clampScale(raw.scale, m),
        enabled: raw.enabled === undefined ? true : Boolean(raw.enabled)
    };
}

function buildState(rawList, screens, primary, metaFn) {
    var list = toArray(rawList);
    var items = [];
    var byId = Object.create(null);
    for (var i = 0; i < list.length; i++) {
        var item = normalizeItem(list[i], i, metaFn);
        if (!item || byId[item.id])
            continue;
        items.push(item);
        byId[item.id] = item;
    }

    var perScreen = Object.create(null);
    var sigParts = [primary, screens.join(",")];
    for (var s = 0; s < screens.length; s++)
        perScreen[screens[s]] = [];

    var activeCount = 0;
    for (var j = 0; j < items.length; j++) {
        var w = items[j];
        if (!w.enabled)
            continue;
        sigParts.push(w.id + ":" + w.type + ":" + w.screen);
        var mounted = false;
        if (w.screen === "*") {
            for (var k = 0; k < screens.length; k++) {
                perScreen[screens[k]].push(w.id);
                mounted = true;
            }
        } else {
            var target = w.screen !== "" ? w.screen : primary;
            if (target !== "" && perScreen[target]) {
                perScreen[target].push(w.id);
                mounted = true;
            }
        }
        if (mounted)
            activeCount++;
    }

    return {
        items: items,
        byId: byId,
        activeCount: activeCount,
        perScreen: perScreen,
        sig: sigParts.join("|")
    };
}

// Convert normalized [0..1] coords to integer pixel top-left inside screen margins.
function pixelPos(normX, normY, screenW, screenH, itemW, itemH, margin, topInset) {
    var travelX = Math.max(0, screenW - margin * 2 - itemW);
    var travelY = Math.max(0, screenH - topInset - margin - itemH);
    return {
        x: Math.round(margin + clamp01(normX) * travelX),
        y: Math.round(topInset + clamp01(normY) * travelY)
    };
}

// Inverse of pixelPos: convert pixel top-left back to 4-decimal normalized [0..1] coords.
function normPos(px, py, screenW, screenH, itemW, itemH, margin, topInset) {
    var travelX = Math.max(0, screenW - margin * 2 - itemW);
    var travelY = Math.max(0, screenH - topInset - margin - itemH);
    var nx = travelX > 0 ? clamp01((px - margin) / travelX) : 0.5;
    var ny = travelY > 0 ? clamp01((py - topInset) / travelY) : 0.5;
    return {
        x: Math.round(nx * 10000) / 10000,
        y: Math.round(ny * 10000) / 10000
    };
}
