.pragma library

// Pure logic for WeatherService: request URLs, response parsing, location
// order, schedule and cache. No I/O; everything comes in as arguments.
//
// Providers: weather from Open-Meteo (PROVIDERS), IP geolocation from
// ipwho.is over HTTPS, and city search from Open-Meteo's geocoding API. A new
// weather provider adds an entry to PROVIDERS with its url() and parse().

const REFRESH_MS = 30 * 60 * 1000;
const STALE_MS = 60 * 60 * 1000;
const RETRY_MS = 5 * 60 * 1000;
const LOCATION_MAX_AGE_MS = 24 * 60 * 60 * 1000;
const MIN_MANUAL_REFRESH_MS = 60 * 1000;
const HOURS = 8;
const DAYS = 5;
const CACHE_VERSION = 1;

const HOSTS = {
    geo: "https://ipwho.is",
    geocoding: "https://geocoding-api.open-meteo.com",
    forecast: "https://api.open-meteo.com"
};

// Only a local test server may replace the hosts (integration tests).
function hosts(testBase) {
    const base = String(testBase ?? "");
    if (/^http:\/\/127\.0\.0\.1:\d{1,5}$/.test(base))
        return { geo: `${base}/ipwho`, geocoding: `${base}/geocoding`, forecast: `${base}/forecast`, test: true };
    return Object.assign({ test: false }, HOSTS);
}

// curl arguments: no shell, HTTPS only (HTTP only for the local test server),
// bounded time and size, failure on HTTP errors.
function curlCommand(url, test) {
    return ["curl", "--silent", "--show-error", "--fail", "--max-time", "15", "--max-filesize", "1000000",
        "--proto", test ? "=http" : "=https", "--header", "Accept: application/json", "--", url];
}

// curl exit codes that mean the network or the host cannot be reached.
function failureKind(outcome, exitCode) {
    if (outcome === "timeout" || [5, 6, 7, 28, 35, 56].includes(exitCode))
        return "offline";
    return "error";
}

function round(value, digits) {
    const f = Math.pow(10, digits);
    return Math.round(value * f) / f;
}

function validCoordinates(lat, lon) {
    return typeof lat === "number" && typeof lon === "number" && isFinite(lat) && isFinite(lon)
        && lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180;
}

// "41.39, 2.17" or "41.39 2.17" -> { latitude, longitude }, or null.
function parseCoordinates(text) {
    const m = /^\s*(-?\d{1,2}(?:\.\d+)?)\s*[,\s]\s*(-?\d{1,3}(?:\.\d+)?)\s*$/.exec(String(text ?? ""));
    if (!m)
        return null;
    const lat = Number(m[1]), lon = Number(m[2]);
    return validCoordinates(lat, lon) ? { latitude: lat, longitude: lon } : null;
}

function clean(text, max) {
    // eslint-disable-next-line no-control-regex
    const t = String(text ?? "").replace(/[\u0000-\u001f\u007f]+/g, " ").replace(/\s+/g, " ").trim();
    return t.length > max ? t.slice(0, max) : t;
}

function geoUrl(h) {
    return `${h.geo}/?fields=success,message,latitude,longitude,city,region,country`;
}

function geocodingUrl(h, city, language) {
    const lang = /^[a-z]{2}$/.test(language) ? language : "en";
    return `${h.geocoding}/v1/search?name=${encodeURIComponent(clean(city, 100))}&count=1&language=${lang}&format=json`;
}

function parseJson(text) {
    try {
        const v = JSON.parse(text);
        return v !== null && typeof v === "object" ? v : null;
    } catch (e) {
        return null;
    }
}

function placeName(parts) {
    return parts.map(p => clean(p, 80)).filter(p => p !== "").filter((p, i, all) => all.indexOf(p) === i).slice(0, 2).join(", ");
}

// ipwho.is answer -> { location } or { error }. Errors may come with HTTP 200
// and success false.
function parseGeo(text, now) {
    const v = parseJson(text);
    if (v === null)
        return { error: "invalid geolocation answer" };
    if (v.success !== true)
        return { error: `geolocation refused: ${clean(v.message, 80) || "no reason"}` };
    if (!validCoordinates(v.latitude, v.longitude))
        return { error: "geolocation answer without coordinates" };
    return {
        location: {
            latitude: round(v.latitude, 2),
            longitude: round(v.longitude, 2),
            name: placeName([v.city, v.region, v.country]),
            source: "ip",
            query: "",
            time: now
        }
    };
}

// Open-Meteo geocoding answer -> { location } or { error }.
function parseGeocoding(text, city, now) {
    const v = parseJson(text);
    if (v === null)
        return { error: "invalid city search answer" };
    const r = Array.isArray(v.results) ? v.results[0] : null;
    if (!r || !validCoordinates(r.latitude, r.longitude))
        return { error: "city not found" };
    return {
        location: {
            latitude: round(r.latitude, 2),
            longitude: round(r.longitude, 2),
            name: placeName([r.name, r.admin1, r.country]),
            source: "city",
            query: clean(city, 100),
            time: now
        }
    };
}

// Where the location comes from, in order (COMPONENT_SPECS.md §16.4):
// automatic: IP, then the last resolved location, then the manual settings;
// otherwise the manual coordinates, else the manual city.
function locationSteps(settings) {
    const manual = parseCoordinates(settings?.coordinates) !== null ? "coordinates"
        : clean(settings?.city, 100) !== "" ? "city" : "";
    const steps = settings?.autoLocate ? ["ip", "cached"] : [];
    if (manual !== "")
        steps.push(manual);
    return steps;
}

// The location to use without asking anyone, or null: a cached one that still
// matches the settings (an IP location younger than a day, the same city), or
// the manual coordinates.
function reusableLocation(step, settings, cached, now) {
    if (step === "coordinates") {
        const c = parseCoordinates(settings.coordinates);
        return { latitude: round(c.latitude, 2), longitude: round(c.longitude, 2), name: "", source: "coordinates", query: "", time: now };
    }
    if (!validLocation(cached))
        return null;
    if (step === "ip" && cached.source === "ip" && now - cached.time >= 0 && now - cached.time < LOCATION_MAX_AGE_MS)
        return cached;
    if (step === "cached")
        return cached;
    if (step === "city" && cached.source === "city" && cached.query === clean(settings.city, 100))
        return cached;
    return null;
}

// Whether a cached location still fits the settings: the first place the
// location would come from accepts it.
function locationFits(settings, cached, now) {
    const first = locationSteps(settings)[0];
    if (first === undefined || !validLocation(cached))
        return false;
    return sameLocation(reusableLocation(first, settings, cached, now), cached);
}

function validLocation(l) {
    return l !== null && typeof l === "object" && validCoordinates(l.latitude, l.longitude)
        && ["ip", "city", "coordinates"].includes(l.source) && typeof l.name === "string"
        && typeof l.query === "string" && typeof l.time === "number";
}

function sameLocation(a, b) {
    return validLocation(a) && validLocation(b) && a.latitude === b.latitude && a.longitude === b.longitude;
}

// WMO weather codes -> condition (translation key "weather.condition.<c>")
// and icon.
function condition(code, isDay) {
    const c = Number(code);
    let name;
    if (c === 0)
        name = "clear";
    else if (c === 1 || c === 2)
        name = "partly";
    else if (c === 3)
        name = "cloudy";
    else if (c === 45 || c === 48)
        name = "fog";
    else if (c >= 51 && c <= 57)
        name = "drizzle";
    else if ((c >= 61 && c <= 67) || (c >= 80 && c <= 82))
        name = "rain";
    else if ((c >= 71 && c <= 77) || c === 85 || c === 86)
        name = "snow";
    else if (c >= 95 && c <= 99)
        name = "storm";
    else
        name = "unknown";
    const night = isDay === false || isDay === 0;
    const icons = {
        clear: night ? "weather-clear-night" : "weather-clear",
        partly: night ? "weather-partly-night" : "weather-partly",
        cloudy: "weather-cloudy",
        fog: "weather-fog",
        drizzle: "weather-drizzle",
        rain: "weather-rain",
        snow: "weather-snow",
        storm: "weather-storm",
        unknown: "unknown"
    };
    return { condition: name, icon: icons[name] };
}

const PROVIDERS = {
    "open-meteo": {
        url(h, location, units) {
            // Fahrenheit goes with miles per hour; Celsius with km/h (the default).
            const unit = units === "fahrenheit" ? "&temperature_unit=fahrenheit&wind_speed_unit=mph" : "";
            return `${h.forecast}/v1/forecast?latitude=${location.latitude}&longitude=${location.longitude}`
                + "&current=temperature_2m,apparent_temperature,weather_code,is_day,relative_humidity_2m"
                + ",wind_speed_10m,wind_direction_10m,wind_gusts_10m,pressure_msl,cloud_cover,uv_index,visibility"
                + "&hourly=temperature_2m,weather_code,precipitation_probability,is_day"
                + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,precipitation_sum,sunrise,sunset"
                + `&timezone=auto&forecast_days=${DAYS + 1}&forecast_hours=${HOURS + 1}${unit}`;
        },
        parse: parseOpenMeteo
    }
};

function providerNames() {
    return Object.keys(PROVIDERS);
}

function num(v) {
    return typeof v === "number" && isFinite(v) ? v : null;
}

function isoHour(text) {
    return /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/.test(String(text)) ? String(text) : null;
}

// "2026-12-04T08:07" -> "08:07", else null.
function hourMinute(text) {
    const t = isoHour(text);
    return t === null ? null : t.slice(11, 16);
}

// A value inside [min, max], rounded to `digits` decimals, or null.
function bounded(v, min, max, digits) {
    const n = num(v);
    return n === null || n < min || n > max ? null : round(n, digits ?? 0);
}

// Wind direction in degrees (where it comes from) -> "n", "ne", ... "nw".
function compass(degrees) {
    const n = num(degrees);
    if (n === null)
        return null;
    return ["n", "ne", "e", "se", "s", "sw", "w", "nw"][Math.round((((n % 360) + 360) % 360) / 45) % 8];
}

// WHO UV index bands: "low" (<3), "moderate", "high" (6-7), "veryHigh" (8-10), "extreme".
function uvLevel(index) {
    const n = num(index);
    if (n === null)
        return null;
    return n < 3 ? "low" : n < 6 ? "moderate" : n < 8 ? "high" : n < 11 ? "veryHigh" : "extreme";
}

// The details of the current conditions; each is null when missing or out of range.
function details(cur) {
    const uv = bounded(cur.uv_index, 0, 30, 0);
    const visibility = bounded(cur.visibility, 0, 1000000, 0);
    return {
        humidity: bounded(cur.relative_humidity_2m, 0, 100, 0),
        windSpeed: bounded(cur.wind_speed_10m, 0, 500, 0),
        windGusts: bounded(cur.wind_gusts_10m, 0, 500, 0),
        windDirection: compass(cur.wind_direction_10m),
        pressure: bounded(cur.pressure_msl, 800, 1200, 0),
        cloudCover: bounded(cur.cloud_cover, 0, 100, 0),
        uv: uv,
        uvLevel: uvLevel(uv),
        // Metres to km; one decimal under 10 km.
        visibility: visibility === null ? null : visibility < 10000 ? round(visibility / 1000, 1) : Math.round(visibility / 1000)
    };
}

// Open-Meteo forecast -> { weather } or { error }. Times are the location's
// local time, as Open-Meteo gives them with timezone=auto.
function parseOpenMeteo(text) {
    const v = parseJson(text);
    if (v === null || v.current === null || typeof v.current !== "object" || !v.hourly || !v.daily)
        return { error: "invalid forecast answer" };
    const cur = v.current;
    const temperature = num(cur.temperature_2m);
    const time = isoHour(cur.time);
    if (temperature === null || time === null)
        return { error: "forecast answer without current weather" };
    const now = Object.assign({ temperature: Math.round(temperature), feelsLike: num(cur.apparent_temperature) === null ? null : Math.round(cur.apparent_temperature), code: Number(cur.weather_code) || 0, time: time },
        condition(cur.weather_code, cur.is_day), details(cur));

    const h = v.hourly;
    const hourly = [];
    const hours = Array.isArray(h.time) ? h.time.slice(0, 48) : [];
    const currentHour = time.slice(0, 13);
    for (let i = 0; i < hours.length && hourly.length < HOURS; i++) {
        const t = isoHour(hours[i]);
        const temp = num(h.temperature_2m?.[i]);
        if (t === null || temp === null || t.slice(0, 13) <= currentHour)
            continue;
        hourly.push(Object.assign({ time: t, hour: t.slice(11, 13), temperature: Math.round(temp), precipitation: num(h.precipitation_probability?.[i]) },
            condition(h.weather_code?.[i], h.is_day?.[i])));
    }

    const d = v.daily;
    const days = [];
    const dates = Array.isArray(d.time) ? d.time.slice(0, 16) : [];
    for (let i = 0; i < dates.length; i++) {
        const date = /^\d{4}-\d{2}-\d{2}$/.test(String(dates[i])) ? String(dates[i]) : null;
        const max = num(d.temperature_2m_max?.[i]), min = num(d.temperature_2m_min?.[i]);
        if (date === null || max === null || min === null)
            continue;
        const sum = num(d.precipitation_sum?.[i]);
        days.push(Object.assign({ date: date, max: Math.round(max), min: Math.round(min), precipitation: num(d.precipitation_probability_max?.[i]),
            precipitationSum: sum === null || sum < 0 ? null : Math.round(sum * 10) / 10,
            sunrise: hourMinute(d.sunrise?.[i]), sunset: hourMinute(d.sunset?.[i]) },
            condition(d.weather_code?.[i], true)));
    }
    const today = days.find(day => day.date === time.slice(0, 10)) ?? null;
    return {
        weather: {
            current: now,
            today: today,
            hourly: hourly,
            daily: days.filter(day => day.date > time.slice(0, 10)).slice(0, DAYS)
        }
    };
}

// When the next forecast request is due: REFRESH_MS after the last success,
// or after failures RETRY_MS doubling up to REFRESH_MS. An attempt that
// neither succeeded nor counted as a failure (no location set) is retried
// after RETRY_MS; only the very first round is due at once.
function nextDue(lastSuccess, lastAttempt, failures) {
    if (failures > 0)
        return lastAttempt + Math.min(REFRESH_MS, RETRY_MS * Math.pow(2, failures - 1));
    if (lastSuccess > 0)
        return lastSuccess + REFRESH_MS;
    return lastAttempt > 0 ? lastAttempt + RETRY_MS : 0;
}

function isStale(fetchedAt, now) {
    return fetchedAt > 0 && now - fetchedAt > STALE_MS;
}

function unitSymbol(units) {
    return units === "fahrenheit" ? "°F" : "°C";
}

function windUnit(units) {
    return units === "fahrenheit" ? "mph" : "km/h";
}

function serializeCache(state) {
    return JSON.stringify({
        version: CACHE_VERSION,
        location: state.location,
        weather: state.weather,
        units: state.units,
        fetchedAt: state.fetchedAt
    });
}

// The cache file's text -> { location, weather, units, fetchedAt } with
// invalid parts dropped, or null.
function parseCache(text) {
    const v = parseJson(text);
    if (v === null || v.version !== CACHE_VERSION)
        return null;
    const location = validLocation(v.location) ? v.location : null;
    const valid = location !== null && v.weather && typeof v.weather === "object" && v.weather.current
        && typeof v.weather.current.temperature === "number" && Array.isArray(v.weather.hourly)
        && Array.isArray(v.weather.daily) && typeof v.fetchedAt === "number";
    return {
        location: location,
        weather: valid ? v.weather : null,
        units: v.units === "fahrenheit" ? "fahrenheit" : "celsius",
        fetchedAt: valid ? v.fetchedAt : 0
    };
}
