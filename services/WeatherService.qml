pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "WeatherApi.js" as Api

// Open-Meteo weather + 5-day forecast via scripts/fetch-json.sh.
Singleton {
    id: root

    readonly property var o: ConfigService.options
    readonly property string manualLocation: String(o.weatherLocation ?? "").trim()
    readonly property bool autoLocation: !!o.weatherAutoLocation
    readonly property string unit: String(o.weatherUnit ?? "C").toUpperCase() === "F" ? "F" : "C"
    readonly property bool configured: manualLocation !== "" || autoLocation
    readonly property string _locKey: manualLocation !== "" ? "m:" + manualLocation : (autoLocation ? "auto" : "off")
    readonly property string cfgKey: _locKey + "|" + unit
    readonly property string _fetchScript: Quickshell.shellPath("scripts/fetch-json.sh")

    readonly property bool ready: _ready
    readonly property bool loading: _loading
    readonly property string error: _error
    readonly property int temp: _temp
    readonly property string icon: _icon
    readonly property string lang: TimeService.language
    readonly property string label: _ready ? Api.labelForWmo(_wmoCode, lang) : ""
    readonly property string locationName: _locationName
    readonly property var days: _rawDays.map(d => ({
        label: Api.weekdayFromIso(d.iso, root.lang), icon: d.icon, high: d.high, low: d.low
    }))

    property bool _ready: false; property bool _loading: false; property string _error: ""
    property int _temp: 0; property int _wmoCode: 0; property string _icon: "weather-cloud"
    property string _locationName: ""; property var _rawDays: []
    property int _reqId: 0; property int _retryCount: 0; property real _fetchedAt: 0
    property string _fetchedKey: ""; property string _coordKey: ""
    property real _lat: 0; property real _lon: 0; property string _place: ""
    property var _activeReq: null; property var _queued: null
    property string _outBuf: ""; property string _errBuf: ""
    property bool _procExited: false; property int _procExitCode: 0
    property bool _outDone: false; property bool _errDone: false

    Component.onCompleted: if (root.configured) startupTimer.restart()

    onCfgKeyChanged: {
        root._reqId += 1;
        retryTimer.stop(); startupTimer.stop(); reloadTimer.stop(); watchdogTimer.stop();
        root._retryCount = 0; root._loading = false; root._error = "";
        root._fetchedAt = 0; root._fetchedKey = "";
        if (root._coordKey !== root._locKey) root._coordKey = "";
        root._activeReq = null; root._queued = null;
        if (fetchProc.running) fetchProc.running = false;
        if (!root.configured) { root._ready = false; root._rawDays = []; root._locationName = ""; }
        else reloadTimer.restart();
    }

    function ensureFresh() {
        if (!root.configured || root._loading) return;
        if (!root._ready || root._fetchedKey !== root.cfgKey || (Date.now() - root._fetchedAt) > 1800000)
            root.refresh();
    }

    function refresh() {
        if (!root.configured) return;
        retryTimer.stop(); startupTimer.stop(); reloadTimer.stop();
        root._retryCount = 0;
        root._startFetch();
    }

    function _startFetch() {
        if (!root.configured) return;
        const reqId = ++root._reqId;
        root._loading = true; root._error = "";
        const locKey = root._locKey;
        if (root._coordKey === locKey && root._place !== "") root._fetchForecast(reqId, root._lat, root._lon, root._place);
        else if (root.manualLocation !== "") root._geocodeManual(reqId, locKey, root.manualLocation);
        else root._locateByIp(reqId, locKey, 0);
    }

    function _getJson(url, reqId, onOk, onErr) {
        root._queued = { url: url, reqId: reqId, onOk: onOk, onErr: onErr };
        if (fetchProc.running) { root._activeReq = null; fetchProc.running = false; }
        else Qt.callLater(root._launchQueued);
    }

    function _launchQueued() {
        if (fetchProc.running || !root._queued) return;
        const q = root._queued; root._queued = null;
        if (q.reqId !== root._reqId) return;
        root._activeReq = q; root._outBuf = ""; root._errBuf = "";
        root._procExited = false; root._outDone = false; root._errDone = false;
        fetchProc.began = false; fetchProc.command = ["bash", root._fetchScript, q.url];
        watchdogTimer.restart(); fetchProc.running = true;
    }

    function _finishFetch() {
        if (!root._procExited || !root._outDone || !root._errDone) return;
        watchdogTimer.stop();
        const req = root._activeReq; root._activeReq = null;
        if (req && req.reqId === root._reqId) {
            if (root._procExitCode !== 0) req.onErr(root._errBuf || "Network unavailable");
            else {
                try { req.onOk(JSON.parse(root._outBuf)); }
                catch (e) { req.onErr("Invalid weather response"); }
            }
        }
        if (root._queued) Qt.callLater(root._launchQueued);
    }

    function _fail(reqId, msg, retryable) {
        if (reqId !== root._reqId) return;
        watchdogTimer.stop();
        root._loading = false; root._error = msg;
        if (retryable && root.configured && root._retryCount < 3) {
            root._retryCount += 1; retryTimer.restart();
        }
    }

    function _geocodeManual(reqId, locKey, raw) {
        const parsed = Api.parseLocation(raw);
        if (parsed.city === "") { root._fail(reqId, "Enter a city name", false); return; }
        root._getJson(Api.geocodeUrl(parsed.city), reqId, data => {
            const match = Api.pickGeocodeMatch(data?.results, parsed);
            if (!match) { root._fail(reqId, "Location not found: " + parsed.city, false); return; }
            root._coordKey = locKey; root._lat = match.lat; root._lon = match.lon; root._place = match.name;
            root._fetchForecast(reqId, match.lat, match.lon, match.name);
        }, msg => root._fail(reqId, msg, true));
    }

    function _locateByIp(reqId, locKey, attempt) {
        const urls = Api.ipGeoUrls;
        const nextOrFail = msg => attempt + 1 < urls.length
            ? root._locateByIp(reqId, locKey, attempt + 1) : root._fail(reqId, msg, true);
        root._getJson(urls[attempt], reqId, data => {
            const loc = Api.parseIpLocation(data);
            if (!loc) { nextOrFail("Could not detect location"); return; }
            root._coordKey = locKey; root._lat = loc.lat; root._lon = loc.lon; root._place = loc.place;
            root._fetchForecast(reqId, loc.lat, loc.lon, loc.place);
        }, nextOrFail);
    }

    function _fetchForecast(reqId, lat, lon, place) {
        root._getJson(Api.forecastUrl(lat, lon, root.unit), reqId, data => {
            const f = Api.parseForecast(data, place, root.lang);
            if (!f) { root._fail(reqId, "Incomplete weather data", true); return; }
            root._temp = f.temp; root._wmoCode = f.wmoCode; root._icon = f.icon;
            root._locationName = f.location; root._rawDays = f.days;
            root._ready = true; root._loading = false; root._error = "";
            root._retryCount = 0; root._fetchedAt = Date.now(); root._fetchedKey = root.cfgKey;
        }, msg => root._fail(reqId, msg, true));
    }

    Timer { id: startupTimer; interval: 2500; onTriggered: root.ensureFresh() }
    Timer { id: reloadTimer; interval: 500; onTriggered: root.ensureFresh() }
    Timer { id: retryTimer; interval: 4000; onTriggered: if (root.configured && !root._loading) root._startFetch() }
    Timer {
        id: watchdogTimer; interval: 35000
        onTriggered: {
            const req = root._activeReq; root._activeReq = null;
            if (fetchProc.running) fetchProc.running = false;
            if (req) req.onErr("Request timed out"); else root._loading = false;
            if (root._queued) Qt.callLater(root._launchQueued);
        }
    }

    Process {
        id: fetchProc
        property bool began: false
        stdout: StdioCollector { onStreamFinished: { root._outBuf = String(this.text || ""); root._outDone = true; root._finishFetch(); } }
        stderr: StdioCollector { onStreamFinished: { root._errBuf = String(this.text || "").trim(); root._errDone = true; root._finishFetch(); } }
        onStarted: fetchProc.began = true
        onRunningChanged: {
            if (!running && !began && root._activeReq) {
                const req = root._activeReq; root._activeReq = null; watchdogTimer.stop();
                req.onErr("Unable to run weather helper");
                if (root._queued) Qt.callLater(root._launchQueued);
            }
        }
        onExited: exitCode => {
            fetchProc.command = [];
            root._procExitCode = exitCode; root._procExited = true;
            root._finishFetch();
        }
    }
}
