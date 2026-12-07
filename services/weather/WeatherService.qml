pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services.config
import "weatherLogic.js" as Logic

// Weather (COMPONENT_SPECS.md §16): current conditions, the next hours and
// five days, from Open-Meteo by default (weather.provider), through curl. No
// API key. Requests run every 30 minutes, never when a view opens.
//
// Location (§16.4), weather.autoLocate (default true): approximate IP
// geolocation through ipwho.is (HTTPS), then the last resolved location, then
// the manual settings. Manual: weather.coordinates ("41.39, 2.17") or
// weather.city, searched with Open-Meteo's geocoding. An IP location is reused
// for a day and a city until it changes. Coordinates are rounded to two
// decimals (about 1 km). The location is never logged.
//
//   - weather: { current: { temperature, feelsLike, condition, icon, time,
//     humidity (%), windSpeed, windGusts (windUnit), windDirection ("n" ...
//     "nw", where it comes from), pressure (hPa), cloudCover (%), uv, uvLevel
//     ("low" ... "extreme"), visibility (km) }, today: { max, min,
//     precipitation, precipitationSum (mm), sunrise, sunset ("HH:mm") } or null, hourly: [{ hour,
//     temperature, condition, icon, precipitation }], daily: [{ date, max,
//     min, condition, icon, precipitation }] } or null. condition is a key
//     for "weather.condition.<condition>"; precipitation is a probability in %
//     or null; any detail may be null; times are the location's local time.
//   - location: { name, source ("ip", "city", "coordinates") } or null.
//   - units: "°C" or "°F" (weather.units); windUnit: "km/h" or "mph".
//   - fetchedAt: when the shown data arrived (ms), 0 without data;
//     stale: older than one hour.
//   - updating: a request is running.
//   - refresh(): asks now; refused while updating or within a minute of the
//     last attempt.
//
// Status: "disabled" (weather.enabled false), "loading" (no data yet),
// "ready", "offline" or "error" (the last attempt failed; the last data stays),
// "noLocation" (no way to locate), "unavailable" (no curl).
//
// Cache: $XDG_CACHE_HOME/mao-shell/weather.json, readable only by the user,
// with the location and the last data, so a restart does not ask again early.
//
// IPC: `qs ipc call weather snapshot` (JSON, without coordinates) and `refresh`.
Singleton {
    id: root

    readonly property var settings: ConfigService.values.weather ?? ({})
    readonly property bool enabled: root.settings.enabled ?? true
    // The clock shows the weather next to the hour and its card in its panel
    // (setting weather.withClock, P5-007).
    readonly property bool withClock: root.settings.withClock ?? false
    readonly property string provider: root.settings.provider ?? "open-meteo"
    readonly property string unitsName: root.settings.units === "fahrenheit" ? "fahrenheit" : "celsius"
    readonly property string units: Logic.unitSymbol(root.unitsName)
    readonly property string windUnit: Logic.windUnit(root.unitsName)

    readonly property string status: d.status
    readonly property string errorString: d.errorString
    readonly property var weather: d.weather
    readonly property var location: d.location === null ? null : { name: d.location.name, source: d.location.source }
    readonly property real fetchedAt: d.fetchedAt
    readonly property bool stale: Logic.isStale(d.fetchedAt, d.now)
    readonly property bool updating: d.step !== ""

    // MAO_SHELL_WEATHER_CACHE_DIR: development runs keep their own (run-nested.sh).
    readonly property string cacheDir: Quickshell.env("MAO_SHELL_WEATHER_CACHE_DIR") || `${Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache"}/mao-shell`
    readonly property string cachePath: `${root.cacheDir}/weather.json`

    function refresh(): bool {
        const now = Date.now();
        if (root.updating || !root.enabled || (!d.hosts.test && now - d.lastAttempt < Logic.MIN_MANUAL_REFRESH_MS))
            return false;
        d.start();
        return true;
    }

    QtObject {
        id: d

        readonly property var hosts: Logic.hosts(Quickshell.env("MAO_SHELL_TEST_WEATHER_URL") ?? "")
        // What decides the location and the data; a change asks again.
        readonly property string key: JSON.stringify([root.enabled, root.provider, root.unitsName,
            !!root.settings.autoLocate, root.settings.city ?? "", root.settings.coordinates ?? ""])

        property string status: "loading"
        property string errorString: ""
        property var location: null
        property var weather: null
        property string weatherUnits: ""
        property real fetchedAt: 0
        property real lastAttempt: 0
        property int failures: 0
        property bool cacheRead: false
        property var cache: null
        property bool started: false
        property real now: Date.now()

        // The running step: "", "ip", "city" or "forecast"; and the location
        // steps still to try.
        property string step: ""
        property var steps: []

        function setStatus(status: string, error: string) {
            if (d.status !== status)
                console.info(log, `status ${status}${error !== "" ? `: ${error}` : ""}`);
            d.status = status;
            d.errorString = error;
        }

        // A new round: locate, then ask for the forecast.
        function start() {
            if (d.step !== "")
                return;
            if (!root.enabled) {
                d.setStatus("disabled", "");
                return;
            }
            if (!Logic.providerNames().includes(root.provider)) {
                d.setStatus("error", `unknown weather provider "${root.provider}"`);
                return;
            }
            d.lastAttempt = Date.now();
            d.steps = Logic.locationSteps(root.settings);
            if (d.weather === null)
                d.setStatus("loading", "");
            d.nextLocationStep("");
        }

        function nextLocationStep(lastError: string) {
            while (d.steps.length > 0) {
                const step = d.steps[0];
                d.steps = d.steps.slice(1);
                const reused = Logic.reusableLocation(step, root.settings, d.location, Date.now());
                if (reused !== null) {
                    d.useLocation(reused);
                    return;
                }
                if (step === "ip") {
                    d.request("ip", Logic.geoUrl(d.hosts));
                    return;
                }
                if (step === "city") {
                    d.request("city", Logic.geocodingUrl(d.hosts, root.settings.city, TranslationService.language));
                    return;
                }
            }
            d.step = "";
            d.failed("noLocation", lastError || "no location: automatic location is off and no city or coordinates are set", 0);
        }

        function useLocation(location: var) {
            if (!Logic.sameLocation(location, d.location)) {
                // The data belongs to the old place.
                d.weather = null;
                d.fetchedAt = 0;
                d.setStatus("loading", "");
            }
            d.location = location;
            console.info(log, `location from ${location.source}`);
            d.request("forecast", Logic.PROVIDERS[root.provider].url(d.hosts, location, root.unitsName));
        }

        function request(step: string, url: string) {
            d.step = step;
            runner.command = Logic.curlCommand(url, d.hosts.test);
            if (!runner.run()) {
                d.step = "";
                if (runner.status === "unavailable")
                    d.setStatus("unavailable", "curl is not available");
            }
        }

        function finished(result: var) {
            const step = d.step;
            const now = Date.now();
            if (result.outcome !== "ok") {
                const kind = Logic.failureKind(result.outcome, result.exitCode);
                if (step === "forecast") {
                    d.step = "";
                    d.failed(kind, `forecast request ${result.outcome}`, 1);
                } else {
                    d.step = "";
                    // A failed request counts, so retries back off.
                    d.failures += 1;
                    d.nextLocationStep(`${step === "ip" ? "geolocation" : "city search"} ${result.outcome}`);
                    if (d.step === "" && d.status === "noLocation")
                        d.setStatus(kind, `${step === "ip" ? "geolocation" : "city search"} ${result.outcome}`);
                }
                return;
            }
            if (step === "ip" || step === "city") {
                const r = step === "ip" ? Logic.parseGeo(result.stdout, now) : Logic.parseGeocoding(result.stdout, root.settings.city, now);
                d.step = "";
                if (r.error) {
                    console.warn(log, r.error);
                    d.nextLocationStep(r.error);
                } else {
                    d.useLocation(r.location);
                }
                return;
            }
            const r = Logic.PROVIDERS[root.provider].parse(result.stdout);
            d.step = "";
            if (r.error) {
                d.failed("error", r.error, 1);
                return;
            }
            d.weather = r.weather;
            d.weatherUnits = root.unitsName;
            d.fetchedAt = now;
            d.now = now;
            d.failures = 0;
            d.setStatus("ready", "");
            d.save();
            d.reschedule();
        }

        function failed(status: string, error: string, count: int) {
            d.failures += count;
            // The last data stays; status says the update failed.
            d.setStatus(status, error);
            if (status !== "noLocation")
                console.warn(log, error);
            d.reschedule();
        }

        function reschedule() {
            const due = Logic.nextDue(d.fetchedAt, d.lastAttempt, d.failures);
            schedule.interval = Math.max(1000, due - Date.now());
            schedule.restart();
            console.debug(log, `next update in ${Math.round(schedule.interval / 60000)} min`);
        }

        function save() {
            if (cacheFile.path === "")
                return;
            cacheFile.setText(Logic.serializeCache({ location: d.location, weather: d.weather, units: d.weatherUnits, fetchedAt: d.fetchedAt }));
        }

        function loadCache(text: string) {
            d.cacheRead = true;
            d.cache = Logic.parseCache(text);
            if (d.cache === null && text.trim() !== "")
                console.warn(log, `ignoring invalid cache ${root.cachePath}`);
            d.begin();
        }

        // Once the cache and the configuration are read: use the cache, then
        // ask now if the data is due, else wait for it.
        function begin() {
            if (d.started || !d.cacheRead || ConfigService.status === "initializing")
                return;
            d.started = true;
            if (d.cache !== null) {
                d.location = d.cache.location;
                if (d.cache.weather !== null && d.cache.units === root.unitsName) {
                    d.weather = d.cache.weather;
                    d.weatherUnits = d.cache.units;
                    d.fetchedAt = d.cache.fetchedAt;
                    d.setStatus("ready", "");
                }
            }
            if (!root.enabled) {
                d.setStatus("disabled", "");
                return;
            }
            // Settings changed while the shell was not running: locate again.
            const fits = Logic.locationFits(root.settings, d.location, Date.now());
            const due = Logic.nextDue(d.fetchedAt, 0, 0);
            if (due <= Date.now() || !fits)
                startDelay.restart();
            else
                d.reschedule();
        }
    }

    CommandRunner {
        id: runner

        label: "weather"
        timeoutMs: 20000
        onFinished: result => d.finished(result)
        onStatusChanged: {
            if (runner.status === "unavailable")
                d.setStatus("unavailable", "curl is not available");
        }
    }

    // The cache directory and file are private (they hold the location).
    CommandRunner {
        id: prepare

        label: "weather cache"
        command: ["sh", "-c", "umask 077 && mkdir -p -- \"$1\" && { [ -e \"$2\" ] || : >\"$2\"; } && chmod 600 -- \"$2\"", "sh", root.cacheDir, root.cachePath]
        timeoutMs: 5000
        onFinished: result => {
            if (result.outcome === "ok") {
                cacheFile.path = root.cachePath;
            } else {
                console.warn(log, "the weather cache cannot be kept on disk");
                d.loadCache("");
            }
        }
    }

    FileView {
        id: cacheFile

        atomicWrites: true
        printErrors: false
        onLoaded: {
            if (!d.cacheRead)
                d.loadCache(cacheFile.text());
        }
        onLoadFailed: err => {
            if (!d.cacheRead) {
                console.warn(log, `cannot read ${root.cachePath}: ${FileViewError.toString(err)}`);
                d.loadCache("");
            }
        }
        onSaveFailed: err => console.warn(log, `cannot write ${root.cachePath}: ${FileViewError.toString(err)}`)
    }

    Timer {
        id: startDelay

        interval: 3000
        onTriggered: d.start()
    }

    Timer {
        id: schedule

        onTriggered: d.start()
    }

    // Moves `stale` along; nothing is requested.
    Timer {
        interval: 60000
        running: d.fetchedAt > 0
        repeat: true
        onTriggered: d.now = Date.now()
    }

    // A change of place, units or provider asks again after a short pause.
    Timer {
        id: settingsChanged

        interval: 1000
        onTriggered: {
            if (d.step !== "") {
                settingsChanged.restart();
                return;
            }
            d.failures = 0;
            if (d.weatherUnits !== "" && d.weatherUnits !== root.unitsName) {
                d.weather = null;
                d.fetchedAt = 0;
            }
            if (!root.settings.autoLocate && d.location !== null && d.location.source === "ip")
                d.location = null;
            d.start();
        }
    }

    Connections {
        target: ConfigService

        function onStatusChanged() {
            d.begin();
        }
    }

    Connections {
        target: d

        function onKeyChanged() {
            if (d.started && ConfigService.status !== "initializing")
                settingsChanged.restart();
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.weather"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "weather"

        function snapshot(): string {
            return JSON.stringify({ status: root.status, errorString: root.errorString, location: root.location, units: root.units, windUnit: root.windUnit,
                fetchedAt: root.fetchedAt, stale: root.stale, updating: root.updating, weather: root.weather });
        }

        function refresh(): string {
            return root.refresh() ? "ok" : "error: request refused";
        }
    }

    Component.onCompleted: prepare.run()
}
