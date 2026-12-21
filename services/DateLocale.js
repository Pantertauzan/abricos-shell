.pragma library

// Pure English ("en") & Romanian ("ro") date/time formatter (independent of system glibc locales).

var _locales = {
    en: {
        daysFull: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"],
        daysShort: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"],
        gridHeaders: ["MO", "TU", "WE", "TH", "FR", "SA", "SU"],
        monthsFull: [
            "January", "February", "March", "April", "May", "June",
            "July", "August", "September", "October", "November", "December"
        ],
        monthsShort: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    },
    ro: {
        daysFull: ["Duminică", "Luni", "Marți", "Miercuri", "Joi", "Vineri", "Sâmbătă"],
        daysShort: ["Dum", "Lun", "Mar", "Mie", "Joi", "Vin", "Sâm"],
        gridHeaders: ["LU", "MA", "MI", "JO", "VI", "SÂ", "DU"],
        monthsFull: [
            "Ianuarie", "Februarie", "Martie", "Aprilie", "Mai", "Iunie",
            "Iulie", "August", "Septembrie", "Octombrie", "Noiembrie", "Decembrie"
        ],
        monthsShort: ["Ian", "Feb", "Mar", "Apr", "Mai", "Iun", "Iul", "Aug", "Sep", "Oct", "Noi", "Dec"]
    }
};

function normLang(lang) {
    return String(lang ?? "").toLowerCase() === "ro" ? "ro" : "en";
}

function dayHeaders(lang) {
    return _locales[normLang(lang)].gridHeaders;
}

function shortWeekday(dayIndex0Sun, lang) {
    var tbl = _locales[normLang(lang)].daysShort;
    return tbl[((dayIndex0Sun % 7) + 7) % 7] || "";
}

function _pad2(n) {
    return n < 10 ? "0" + n : String(n);
}

function _pad4(n) {
    var s = String(Math.abs(n));
    while (s.length < 4) s = "0" + s;
    return n < 0 ? "-" + s : s;
}

// Formats a JS Date using Qt date/time tokens (dddd, ddd, dd, d, MMMM, MMM, MM, M,
// yyyy, yy, HH, H, hh, h, mm, m, ss, s, AP, ap, and single-quoted literals).
function formatDateTime(dt, pattern, lang) {
    if (!(dt instanceof Date) || isNaN(dt.getTime()))
        return "";
    var fmt = String(pattern ?? "");
    if (fmt === "")
        return "";
    var loc = _locales[normLang(lang)];
    var has12h = /ap|AP/.test(fmt.replace(/'[^']*'/g, ""));
    var H24 = dt.getHours();
    var h12 = (H24 % 12) || 12;
    var out = "";
    var i = 0;
    var n = fmt.length;

    while (i < n) {
        var ch = fmt[i];
        if (ch === "'") {
            if (i + 1 < n && fmt[i + 1] === "'") {
                out += "'";
                i += 2;
                continue;
            }
            var end = fmt.indexOf("'", i + 1);
            if (end < 0) {
                out += fmt.slice(i + 1);
                break;
            }
            out += fmt.slice(i + 1, end);
            i = end + 1;
            continue;
        }
        if (fmt.startsWith("dddd", i)) { out += loc.daysFull[dt.getDay()]; i += 4; continue; }
        if (fmt.startsWith("ddd", i))  { out += loc.daysShort[dt.getDay()]; i += 3; continue; }
        if (fmt.startsWith("dd", i))   { out += _pad2(dt.getDate()); i += 2; continue; }
        if (ch === "d")                { out += String(dt.getDate()); i += 1; continue; }

        if (fmt.startsWith("MMMM", i)) { out += loc.monthsFull[dt.getMonth()]; i += 4; continue; }
        if (fmt.startsWith("MMM", i))  { out += loc.monthsShort[dt.getMonth()]; i += 3; continue; }
        if (fmt.startsWith("MM", i))   { out += _pad2(dt.getMonth() + 1); i += 2; continue; }
        if (ch === "M")                { out += String(dt.getMonth() + 1); i += 1; continue; }

        if (fmt.startsWith("yyyy", i)) { out += _pad4(dt.getFullYear()); i += 4; continue; }
        if (fmt.startsWith("yy", i))   { out += _pad2(dt.getFullYear() % 100); i += 2; continue; }

        if (fmt.startsWith("HH", i))   { out += _pad2(H24); i += 2; continue; }
        if (ch === "H")                { out += String(H24); i += 1; continue; }
        if (fmt.startsWith("hh", i))   { out += _pad2(has12h ? h12 : H24); i += 2; continue; }
        if (ch === "h")                { out += String(has12h ? h12 : H24); i += 1; continue; }

        if (fmt.startsWith("mm", i))   { out += _pad2(dt.getMinutes()); i += 2; continue; }
        if (ch === "m")                { out += String(dt.getMinutes()); i += 1; continue; }
        if (fmt.startsWith("ss", i))   { out += _pad2(dt.getSeconds()); i += 2; continue; }
        if (ch === "s")                { out += String(dt.getSeconds()); i += 1; continue; }

        if (fmt.startsWith("AP", i))   { out += H24 < 12 ? "AM" : "PM"; i += 2; continue; }
        if (fmt.startsWith("ap", i))   { out += H24 < 12 ? "am" : "pm"; i += 2; continue; }

        out += ch;
        i += 1;
    }
    return out;
}
