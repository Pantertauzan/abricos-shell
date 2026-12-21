.pragma library

// Pure parsing helpers for WeatherService: location strings (/Continent/Country/City or City),
// Open-Meteo geocoding match selection, WMO weather code mapping, and 5-day forecast extraction.

var _countryAliases = {
    usa: "united states", us: "united states", uk: "united kingdom", gb: "united kingdom",
    uae: "united arab emirates", ro: "romania", md: "moldova", de: "germany",
    fr: "france", es: "spain", it: "italy", nl: "netherlands", pl: "poland",
    ca: "canada", au: "australia", jp: "japan", br: "brazil", ua: "ukraine"
};

var _dayNames = {
    en: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"],
    ro: ["Dum", "Lun", "Mar", "Mie", "Joi", "Vin", "Sâm"]
};

// Accepts: "/Europe/Moldova/Chisinau", "Europe/Chisinau", "Bucharest, Romania", or "London".
function parseLocation(raw) {
    var s = String(raw ?? "").trim().replace(/^\/+|\/+$/g, "");
    if (s === "")
        return { city: "", country: "", continent: "" };
    if (s.indexOf("/") >= 0) {
        var parts = s.split("/").map(function(p) { return p.trim().replace(/_/g, " "); })
                     .filter(function(p) { return p !== ""; });
        if (parts.length >= 3)
            return { continent: parts[0], country: parts[1], city: parts.slice(2).join(" ") };
        if (parts.length === 2)
            return { continent: parts[0], country: "", city: parts[1] };
        return { continent: "", country: "", city: parts[0] || "" };
    }
    if (s.indexOf(",") >= 0) {
        var cp = s.split(",").map(function(p) { return p.trim(); }).filter(function(p) { return p !== ""; });
        return { continent: "", city: cp[0] || "", country: cp.slice(1).join(" ") };
    }
    return { continent: "", country: "", city: s.replace(/_/g, " ") };
}

function _norm(s) {
    return String(s ?? "").trim().toLowerCase();
}

function pickGeocodeMatch(results, parsed) {
    if (!Array.isArray(results) || results.length === 0)
        return null;
    var wantCountry = _norm(parsed.country);
    var aliasCountry = Object.prototype.hasOwnProperty.call(_countryAliases, wantCountry)
        ? _countryAliases[wantCountry] : wantCountry;
    var wantCont = _norm(parsed.continent);
    var best = null;
    var bestScore = -1;
    for (var i = 0; i < results.length; i++) {
        var r = results[i];
        if (!r || typeof r.latitude !== "number" || typeof r.longitude !== "number"
                || !isFinite(r.latitude) || !isFinite(r.longitude))
            continue;
        var score = 0;
        var rc = _norm(r.country);
        var rcode = _norm(r.country_code);
        var rtz = _norm(r.timezone);
        var radmin = _norm(r.admin1);
        if (wantCountry !== "") {
            if (rc === aliasCountry || rc === wantCountry || rcode === wantCountry)
                score += 10;
            else if (rc.indexOf(aliasCountry) >= 0 || radmin.indexOf(wantCountry) >= 0)
                score += 6;
        }
        if (wantCont !== "" && rtz.indexOf(wantCont + "/") === 0)
            score += 5;
        if (score > bestScore) {
            bestScore = score;
            best = r;
        }
    }
    if (!best)
        return null;
    return {
        lat: best.latitude,
        lon: best.longitude,
        name: String(best.name || parsed.city || "")
    };
}

function iconForWmo(code, isDay) {
    var c = Number(code) || 0;
    if (c === 0) return isDay ? "weather-sun" : "weather-moon";
    if (c === 1 || c === 2) return isDay ? "weather-partly" : "weather-moon";
    if (c === 3) return "weather-cloud";
    if (c === 45 || c === 48) return "weather-fog";
    if ((c >= 51 && c <= 67) || (c >= 80 && c <= 82)) return "weather-rain";
    if ((c >= 71 && c <= 77) || c === 85 || c === 86) return "weather-snow";
    if (c >= 95) return "weather-storm";
    return "weather-cloud";
}

function labelForWmo(code, lang) {
    var ro = String(lang ?? "").toLowerCase() === "ro";
    var c = Number(code) || 0;
    if (c === 0) return ro ? "Senin" : "Clear";
    if (c === 1 || c === 2) return ro ? "Parțial noros" : "Partly cloudy";
    if (c === 3) return ro ? "Înnorat" : "Cloudy";
    if (c === 45 || c === 48) return ro ? "Ceață" : "Fog";
    if (c >= 51 && c <= 57) return ro ? "Burniță" : "Drizzle";
    if ((c >= 61 && c <= 67) || (c >= 80 && c <= 82)) return ro ? "Ploaie" : "Rain";
    if ((c >= 71 && c <= 77) || c === 85 || c === 86) return ro ? "Ninsoare" : "Snow";
    if (c >= 95) return ro ? "Furtună" : "Thunderstorm";
    return ro ? "Înnorat" : "Cloudy";
}

function weekdayFromIso(isoDate, lang) {
    var m = /^(\d{4})-(\d{2})-(\d{2})/.exec(String(isoDate ?? ""));
    if (!m) return "";
    var d = new Date(parseInt(m[1], 10), parseInt(m[2], 10) - 1, parseInt(m[3], 10));
    var tbl = String(lang ?? "").toLowerCase() === "ro" ? _dayNames.ro : _dayNames.en;
    return tbl[d.getDay()] || "";
}

function parseForecast(data, placeName, lang) {
    if (!data || !data.current || !data.daily)
        return null;
    var cur = data.current;
    var curTemp = Number(cur.temperature_2m);
    if (!isFinite(curTemp))
        return null;
    var daily = data.daily;
    var times = Array.isArray(daily.time) ? daily.time : [];
    var codes = Array.isArray(daily.weather_code) ? daily.weather_code : [];
    var highs = Array.isArray(daily.temperature_2m_max) ? daily.temperature_2m_max : [];
    var lows = Array.isArray(daily.temperature_2m_min) ? daily.temperature_2m_min : [];
    var days = [];
    var count = Math.min(5, times.length, codes.length, highs.length, lows.length);
    for (var i = 0; i < count; i++) {
        var hi = Number(highs[i]);
        var lo = Number(lows[i]);
        if (!isFinite(hi) || !isFinite(lo))
            continue;
        days.push({
            iso: String(times[i] ?? ""),
            label: weekdayFromIso(times[i], lang),
            icon: iconForWmo(codes[i], true),
            high: Math.round(hi),
            low: Math.round(lo)
        });
    }
    var isDay = cur.is_day === undefined ? true : Number(cur.is_day) !== 0;
    return {
        temp: Math.round(curTemp),
        wmoCode: Number(cur.weather_code) || 0,
        icon: iconForWmo(cur.weather_code, isDay),
        label: labelForWmo(cur.weather_code, lang),
        location: String(placeName ?? ""),
        days: days
    };
}

var ipGeoUrls = [
    "https://get.geojs.io/v1/ip/geo.json",
    "https://ipwho.is/",
    "https://ipapi.co/json/"
];

function geocodeUrl(city) {
    return "https://geocoding-api.open-meteo.com/v1/search?name="
        + encodeURIComponent(city) + "&count=10&language=en&format=json";
}

function parseIpLocation(data) {
    if (!data || data.success === false || data.status === "fail")
        return null;
    var lat = parseFloat(data.latitude !== undefined ? data.latitude : data.lat);
    var lon = parseFloat(data.longitude !== undefined ? data.longitude : data.lon);
    if (!isFinite(lat) || !isFinite(lon))
        return null;
    return {
        lat: lat,
        lon: lon,
        place: String(data.city || data.regionName || data.region || data.country || "Local")
    };
}

function forecastUrl(lat, lon, unit) {
    var tUnit = unit === "F" ? "fahrenheit" : "celsius";
    return "https://api.open-meteo.com/v1/forecast?latitude=" + Number(lat).toFixed(4)
        + "&longitude=" + Number(lon).toFixed(4)
        + "&current=temperature_2m,weather_code,is_day"
        + "&daily=weather_code,temperature_2m_max,temperature_2m_min"
        + "&timezone=auto&forecast_days=5&temperature_unit=" + tUnit;
}
