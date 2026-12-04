#!/usr/bin/env bash
# Integration test for services/weather/WeatherService.qml (P4-015) against a
# local fake server (lib/fake_weather_server.py) standing in for ipwho.is and
# Open-Meteo: no request leaves the machine.
#
# - automatic location by IP, the forecast parsed, the cache private and
#   reused after a restart without asking again;
# - a manual refresh reuses the IP location; failures keep the last data
#   (error, offline), and old data is marked stale;
# - location order: refused geolocation falls back to the city; coordinates
#   need no lookup; nothing set means noLocation;
# - unit and enabled settings apply live; the location is never logged or
#   given by IPC.

set -euo pipefail

TEST_NAME="weather-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
# shellcheck source=tests/integration/lib/fakes.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/fakes.sh"

trap 'stop_fakes; stop_shell; cleanup' EXIT

for tool in curl jq; do
    command -v "$tool" >/dev/null || { echo "$TEST_NAME: $tool is not installed" >&2; exit 1; }
done

cache="$tmp/cache/mao-shell/weather.json"
snap() { ipc weather snapshot | jq -c "$1"; }
is() { [[ "$(snap "$1")" == "$2" ]]; }
requests() { grep -c "^request $1" "$tmp/server.out" || true; }
config() { mkdir -p "$tmp/mao-shell"; printf '{"version": 1, "weather": %s}\n' "$1" >"$cfg"; }
weather_shell() { start_shell MAO_SHELL_TEST_WEATHER_URL="${1:-$base}"; }

start_fake server fake_weather_server.py http
base="http://127.0.0.1:$(sed -n 's/^port //p' "$tmp/server.out")"

section "automatic location and forecast"
weather_shell
wait_for "loading at first" is .status '"loading"'
sleep 3.5
wait_for "ready" is .status '"ready"'
expect "location from IP" "$(snap .location)" '{"name":"Barcelona, Catalonia","source":"ip"}'
expect "current" "$(snap '.weather.current | [.temperature, .feelsLike, .condition, .icon]')" '[18,16,"clear","weather-clear"]'
expect "today" "$(snap '.weather.today | [.max, .min, .precipitation]')" '[20,9,10]'
expect "today's details" "$(snap '.weather.today | [.precipitationSum, .sunrise, .sunset]')" '[1.2,"08:07","17:22"]'
expect "current details" "$(snap '.weather.current | [.humidity, .windSpeed, .windGusts, .windDirection, .pressure, .cloudCover, .uv, .uvLevel, .visibility]')" '[65,12,25,"nw",1015,20,3,"moderate",24]'
expect "eight hours after the current one" "$(snap '.weather.hourly | length')" "8"
expect "hourly conditions" "$(snap '[.weather.hourly[].condition]')" '["partly","cloudy","fog","rain","rain","snow","storm","partly"]'
expect "night icon" "$(snap '.weather.hourly[7].icon')" '"weather-partly-night"'
expect "five days after today" "$(snap '[.weather.daily[] | [.max, .min, .condition]]')" '[[17,8,"cloudy"],[14,7,"rain"],[9,1,"snow"],[15,6,"storm"],[19,8,"partly"]]'
expect "units" "$(snap .units)" '"°C"'
expect "not stale" "$(snap .stale)" "false"
check "coordinates rounded in the request" grep -q "^request /forecast/v1/forecast?latitude=41.39&longitude=2.16&" "$tmp/server.out"
expect "one geolocation" "$(requests /ipwho)" "1"
expect "cache is private" "$(stat -c %a "$cache")" "600"
check "cache has the data" jq -e '.weather.current.temperature == 18 and .location.source == "ip"' "$cache"
check "no coordinates by IPC" bash -c "! qs ipc --pid $qs_pid call weather snapshot | grep -q latitude"

section "no request on restart or early refresh"
stop_shell
weather_shell
wait_for "ready from the cache" is .status '"ready"'
sleep 4
expect "no new geolocation" "$(requests /ipwho)" "1"
expect "no new forecast" "$(requests /forecast)" "1"
fake server "temp 21"
expect "refresh" "$(ipc weather refresh)" "ok"
wait_for "refreshed" is .weather.current.temperature "21"
expect "IP location reused" "$(requests /ipwho)" "1"

section "failures keep the last data"
fake server "forecast fail"
ipc weather refresh >/dev/null
wait_for "error" is .status '"error"'
expect "data kept" "$(snap .weather.current.temperature)" "21"
fake server "forecast invalid"
ipc weather refresh >/dev/null
wait_for "invalid answer is an error" is .errorString '"invalid forecast answer"'
fake server "forecast ok"
stop_shell
weather_shell "http://127.0.0.1:1"
wait_for "ready from the cache" is .status '"ready"'
ipc weather refresh >/dev/null
wait_for "offline" is .status '"offline"'
expect "data kept offline" "$(snap .weather.current.temperature)" "21"
stop_shell

section "stale data"
jq '.fetchedAt -= 7200000' "$cache" >"$tmp/old.json" && cat "$tmp/old.json" >"$cache"
fake server "forecast fail"
weather_shell
wait_for "old data shown" is .weather.current.temperature "21"
expect "stale" "$(snap .stale)" "true"
sleep 3.5
wait_for "due update failed" is .status '"error"'
fake server "forecast ok"
ipc weather refresh >/dev/null
wait_for "fresh again" is .stale "false"
stop_shell

section "location order"
rm -f "$cache"
fake server "geo refuse"
config '{"autoLocate": true, "city": "Madrid"}'
weather_shell
sleep 3.5
wait_for "refused geolocation falls back to the city" is .location '{"name":"Madrid, Spain","source":"city"}'
check "refusal logged" grep -q "mao.services.weather: geolocation refused: Rate limit exceeded" "$log"
wait_for "ready" is .status '"ready"'
stop_shell
fake server "geo ok"
before="$(requests /ipwho)"
config '{"autoLocate": false, "coordinates": "40.0, -3.5"}'
weather_shell
sleep 3.5
wait_for "coordinates used" is .location '{"name":"","source":"coordinates"}'
check "forecast for the coordinates" grep -q "^request /forecast/v1/forecast?latitude=40&longitude=-3.5&" "$tmp/server.out"
expect "no geolocation" "$(requests /ipwho)" "$before"
stop_shell
rm -f "$cache"
config '{"autoLocate": false}'
weather_shell
sleep 3.5
wait_for "noLocation" is .status '"noLocation"'
stop_shell
fake server "city none"
config '{"autoLocate": false, "city": "Nowhere"}'
weather_shell
sleep 3.5
wait_for "unknown city" is .errorString '"city not found"'
expect "unknown city status" "$(snap .status)" '"noLocation"'
fake server "city ok"

section "live settings"
expect "back to automatic" "$(ipc config set weather.autoLocate true)" "ok"
wait_for "located by IP after the change" is .location.source '"ip"'
expect "fahrenheit" "$(ipc config set weather.units '"fahrenheit"')" "ok"
wait_for "units follow" is .units '"°F"'
wait_for "fahrenheit data (21 °C + 32)" is .weather.current.temperature "53"
check "fahrenheit and mph requested" grep -q "temperature_unit=fahrenheit&wind_speed_unit=mph" "$tmp/server.out"
expect "wind unit follows" "$(snap .windUnit)" '"mph"'
expect "unknown provider" "$(ipc config set weather.provider '"nope"')" "ok"
wait_for "unknown provider is an error" is .errorString '"unknown weather provider \"nope\""'
ipc config set weather.provider '"open-meteo"' >/dev/null
expect "turn off" "$(ipc config set weather.enabled false)" "ok"
wait_for "disabled" is .status '"disabled"'
expect "no refresh when off" "$(ipc weather refresh)" "error: request refused"

section "privacy"
check "place not logged" bash -c "! grep -qE 'Barcelona|Madrid|Nowhere' '$log'"
check "coordinates not logged" bash -c "! grep -qE '41\.39|2\.16|40\.4' '$log'"

stop_shell
stop_fakes
finish
