import QtQuick
import QtTest
import "../../../services/weather/weatherLogic.js" as Logic

TestCase {
    name: "WeatherLogic"

    readonly property var real: Logic.hosts("")

    function test_hosts() {
        compare(real.test, false);
        compare(real.geo, "https://ipwho.is");
        const t = Logic.hosts("http://127.0.0.1:8080");
        compare(t.test, true);
        compare(t.forecast, "http://127.0.0.1:8080/forecast");
        compare(Logic.hosts("http://example.com:80").test, false);
        compare(Logic.hosts("http://127.0.0.1:80/x").test, false);
    }

    function test_curlCommand() {
        const c = Logic.curlCommand("https://x/y", false);
        compare(c[0], "curl");
        compare(c[c.indexOf("--proto") + 1], "=https");
        compare(c[c.length - 2], "--");
        compare(c[c.length - 1], "https://x/y");
        const t = Logic.curlCommand("http://127.0.0.1:1/y", true);
        compare(t[t.indexOf("--proto") + 1], "=http");
    }

    function test_failureKind() {
        compare(Logic.failureKind("failed", 6), "offline");
        compare(Logic.failureKind("failed", 7), "offline");
        compare(Logic.failureKind("timeout", -1), "offline");
        compare(Logic.failureKind("failed", 22), "error");
    }

    function test_parseCoordinates() {
        compare(Logic.parseCoordinates("41.39, 2.17"), { latitude: 41.39, longitude: 2.17 });
        compare(Logic.parseCoordinates("-33.9 151.2"), { latitude: -33.9, longitude: 151.2 });
        compare(Logic.parseCoordinates("91, 0"), null);
        compare(Logic.parseCoordinates("10, 181"), null);
        compare(Logic.parseCoordinates("Barcelona"), null);
        compare(Logic.parseCoordinates(""), null);
    }

    function test_urls() {
        compare(Logic.geoUrl(real), "https://ipwho.is/?fields=success,message,latitude,longitude,city,region,country");
        compare(Logic.geocodingUrl(real, "São Paulo & co", "es"),
            "https://geocoding-api.open-meteo.com/v1/search?name=S%C3%A3o%20Paulo%20%26%20co&count=1&language=es&format=json");
        verify(Logic.geocodingUrl(real, "x", "auto").indexOf("language=en") > 0);
        const url = Logic.PROVIDERS["open-meteo"].url(real, { latitude: 41.39, longitude: 2.16 }, "fahrenheit");
        verify(url.startsWith("https://api.open-meteo.com/v1/forecast?latitude=41.39&longitude=2.16&"));
        verify(url.indexOf("temperature_unit=fahrenheit") > 0);
        verify(Logic.PROVIDERS["open-meteo"].url(real, { latitude: 1, longitude: 2 }, "celsius").indexOf("temperature_unit") < 0);
        compare(Logic.providerNames(), ["open-meteo"]);
    }

    function test_parseGeo() {
        const ok = Logic.parseGeo('{"success":true,"latitude":41.38879,"longitude":2.15899,"city":"Barcelona","region":"Catalonia","country":"Spain"}', 5);
        compare(ok.location, { latitude: 41.39, longitude: 2.16, name: "Barcelona, Catalonia", source: "ip", query: "", time: 5 });
        compare(Logic.parseGeo('{"success":false,"message":"Rate limit exceeded"}', 0).error, "geolocation refused: Rate limit exceeded");
        compare(Logic.parseGeo('{"success":true}', 0).error, "geolocation answer without coordinates");
        compare(Logic.parseGeo("<html>", 0).error, "invalid geolocation answer");
        compare(Logic.parseGeo('{"success":true,"latitude":1,"longitude":2,"city":"A","region":"A","country":"B"}', 0).location.name, "A, B");
    }

    function test_parseGeocoding() {
        const ok = Logic.parseGeocoding('{"results":[{"name":"Madrid","latitude":40.4165,"longitude":-3.70256,"admin1":"Madrid","country":"Spain"}]}', " Madrid ", 1);
        compare(ok.location, { latitude: 40.42, longitude: -3.7, name: "Madrid, Spain", source: "city", query: "Madrid", time: 1 });
        compare(Logic.parseGeocoding('{}', "x", 0).error, "city not found");
        compare(Logic.parseGeocoding('nope', "x", 0).error, "invalid city search answer");
    }

    function test_locationSteps() {
        compare(Logic.locationSteps({ autoLocate: true }), ["ip", "cached"]);
        compare(Logic.locationSteps({ autoLocate: true, city: "Madrid" }), ["ip", "cached", "city"]);
        compare(Logic.locationSteps({ autoLocate: false, city: "Madrid", coordinates: "1,2" }), ["coordinates"]);
        compare(Logic.locationSteps({ autoLocate: false, coordinates: "bad", city: "Madrid" }), ["city"]);
        compare(Logic.locationSteps({ autoLocate: false }), []);
    }

    function test_reusableLocation() {
        const day = 24 * 3600000;
        const ip = { latitude: 1, longitude: 2, name: "A", source: "ip", query: "", time: 0 };
        compare(Logic.reusableLocation("ip", {}, ip, day - 1), ip);
        compare(Logic.reusableLocation("ip", {}, ip, day), null);
        compare(Logic.reusableLocation("cached", {}, ip, 10 * day), ip);
        compare(Logic.reusableLocation("cached", {}, null, 0), null);
        const city = { latitude: 1, longitude: 2, name: "M", source: "city", query: "Madrid", time: 0 };
        compare(Logic.reusableLocation("city", { city: "Madrid" }, city, 0), city);
        compare(Logic.reusableLocation("city", { city: "Paris" }, city, 0), null);
        compare(Logic.reusableLocation("ip", {}, city, 0), null);
        compare(Logic.reusableLocation("coordinates", { coordinates: "40.123, -3.456" }, null, 7),
            { latitude: 40.12, longitude: -3.46, name: "", source: "coordinates", query: "", time: 7 });
    }

    function test_locationFits() {
        const ip = { latitude: 1, longitude: 2, name: "A", source: "ip", query: "", time: 0 };
        verify(Logic.locationFits({ autoLocate: true }, ip, 1000));
        verify(!Logic.locationFits({ autoLocate: false, city: "Madrid" }, ip, 1000));
        verify(!Logic.locationFits({ autoLocate: false }, ip, 1000));
        verify(Logic.locationFits({ autoLocate: false, coordinates: "1, 2" }, ip, 1000));
        verify(!Logic.locationFits({ autoLocate: true }, null, 0));
    }

    function test_condition() {
        compare(Logic.condition(0, 1), { condition: "clear", icon: "weather-clear" });
        compare(Logic.condition(0, 0), { condition: "clear", icon: "weather-clear-night" });
        compare(Logic.condition(2, false).icon, "weather-partly-night");
        compare(Logic.condition(3, 1).condition, "cloudy");
        compare(Logic.condition(48, 1).condition, "fog");
        compare(Logic.condition(55, 1).condition, "drizzle");
        compare(Logic.condition(66, 1).condition, "rain");
        compare(Logic.condition(81, 1).condition, "rain");
        compare(Logic.condition(86, 1).condition, "snow");
        compare(Logic.condition(99, 1).condition, "storm");
        compare(Logic.condition(42, 1), { condition: "unknown", icon: "unknown" });
        compare(Logic.condition(undefined, 1).condition, "unknown");
    }

    function test_parseOpenMeteo() {
        const answer = {
            current: { time: "2026-12-04T14:15", temperature_2m: 18.4, apparent_temperature: 16.2, weather_code: 0, is_day: 1 },
            hourly: {
                time: ["2026-12-04T14:00", "2026-12-04T15:00", "2026-12-04T16:00", "bad"],
                temperature_2m: [18, 17.6, null, 3],
                weather_code: [0, 61, 3, 0],
                precipitation_probability: [0, 40, 10, 0],
                is_day: [1, 1, 0, 0]
            },
            daily: {
                time: ["2026-12-04", "2026-12-05", "2026-12-06"],
                weather_code: [0, 3, 95],
                temperature_2m_max: [20.4, 17, 15],
                temperature_2m_min: [9.4, "x", 6],
                precipitation_probability_max: [10, 20, null]
            }
        };
        const r = Logic.parseOpenMeteo(JSON.stringify(answer)).weather;
        compare(r.current.temperature, 18);
        compare(r.current.feelsLike, 16);
        compare(r.current.condition, "clear");
        compare(r.today, { date: "2026-12-04", max: 20, min: 9, precipitation: 10, precipitationSum: null, sunrise: null, sunset: null, condition: "clear", icon: "weather-clear" });
        compare(r.hourly.length, 1);
        compare(r.hourly[0].hour, "15");
        compare(r.hourly[0].condition, "rain");
        compare(r.hourly[0].precipitation, 40);
        compare(r.daily.length, 1);
        compare(r.daily[0].date, "2026-12-06");
        compare(r.daily[0].precipitation, null);
        compare(Logic.parseOpenMeteo("{}").error, "invalid forecast answer");
        compare(Logic.parseOpenMeteo("nope").error, "invalid forecast answer");
        compare(Logic.parseOpenMeteo('{"current":{"time":"x"},"hourly":{},"daily":{}}').error, "forecast answer without current weather");
    }

    function test_details() {
        const d = Logic.details({ relative_humidity_2m: 65.4, wind_speed_10m: 12.4, wind_gusts_10m: 25.6, wind_direction_10m: 315,
            pressure_msl: 1015.3, cloud_cover: 20, uv_index: 3.2, visibility: 24140 });
        compare(d, { humidity: 65, windSpeed: 12, windGusts: 26, windDirection: "nw", pressure: 1015, cloudCover: 20, uv: 3, uvLevel: "moderate", visibility: 24 });
        const missing = Logic.details({ relative_humidity_2m: 140, pressure_msl: "x", visibility: 850 });
        compare(missing.humidity, null);
        compare(missing.pressure, null);
        compare(missing.windDirection, null);
        compare(missing.uvLevel, null);
        compare(missing.visibility, 0.9);
        compare(Logic.compass(0), "n");
        compare(Logic.compass(22), "n");
        compare(Logic.compass(23), "ne");
        compare(Logic.compass(180), "s");
        compare(Logic.compass(359), "n");
        compare(Logic.compass(-90), "w");
        compare(Logic.uvLevel(2.9), "low");
        compare(Logic.uvLevel(6), "high");
        compare(Logic.uvLevel(10), "veryHigh");
        compare(Logic.uvLevel(11), "extreme");
        compare(Logic.hourMinute("2026-12-04T08:07"), "08:07");
        compare(Logic.hourMinute("08:07"), null);
        compare(Logic.windUnit("fahrenheit"), "mph");
        compare(Logic.windUnit("celsius"), "km/h");
    }

    function test_schedule() {
        const min = 60000;
        compare(Logic.nextDue(0, 0, 0), 0);
        compare(Logic.nextDue(1000, 0, 0), 1000 + 30 * min);
        compare(Logic.nextDue(0, 1000, 1), 1000 + 5 * min);
        compare(Logic.nextDue(0, 1000, 2), 1000 + 10 * min);
        compare(Logic.nextDue(0, 1000, 9), 1000 + 30 * min);
        // An attempt that failed without counting (no location) waits too: never a loop.
        compare(Logic.nextDue(0, 1000, 0), 1000 + 5 * min);
        verify(!Logic.isStale(0, 1e12));
        verify(!Logic.isStale(1000, 1000 + 60 * min));
        verify(Logic.isStale(1000, 1001 + 60 * min));
        compare(Logic.unitSymbol("fahrenheit"), "°F");
        compare(Logic.unitSymbol("x"), "°C");
    }

    function test_cache() {
        const location = { latitude: 1, longitude: 2, name: "A", source: "ip", query: "", time: 3 };
        const weather = { current: { temperature: 5 }, today: null, hourly: [], daily: [] };
        const text = Logic.serializeCache({ location: location, weather: weather, units: "celsius", fetchedAt: 9 });
        compare(Logic.parseCache(text), { location: location, weather: weather, units: "celsius", fetchedAt: 9 });
        const noWeather = Logic.parseCache(JSON.stringify({ version: 1, location: location, weather: { current: {} }, fetchedAt: 9 }));
        compare(noWeather.weather, null);
        compare(noWeather.fetchedAt, 0);
        compare(noWeather.location, location);
        compare(Logic.parseCache(JSON.stringify({ version: 2 })), null);
        compare(Logic.parseCache(""), null);
        compare(Logic.parseCache(JSON.stringify({ version: 1, location: { latitude: 99, longitude: 0 } })).location, null);
    }
}
