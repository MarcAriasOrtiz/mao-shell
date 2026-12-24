#!/usr/bin/env bash
# Integration test for services/config/SettingsService.qml and the settings
# window module (P4-019), headless with a temporary configuration.

set -euo pipefail

TEST_NAME="settings-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

st() { ipc settings status | jq -c "$1"; }
st_is() { [[ "$(st "$1")" == "$2" ]]; }
set_() { ipc settings set "$1" "$2"; }
saved() { jq -c "$1" "$cfg"; }
saved_is() { [[ "$(saved "$1")" == "$2" ]]; }
module_is() { [[ "$(ipc modules list | jq -r '.[] | select(.name == "settings") | .status')" == "$1" ]]; }

section "window"
start_shell
wait_for "module active" module_is active
expect "closed at start" "$(st .open)" "false"
expect "open a section" "$(ipc settings open weather)" "ok"
expect "open on it" "$(st '[.open, .section]')" '[true,"weather"]'
ipc settings open nowhere >/dev/null
expect "unknown section keeps the last one" "$(st .section)" '"weather"'
ipc settings close >/dev/null
expect "closed" "$(st .open)" "false"
ipc settings open "" >/dev/null
expect "reopens on the last section" "$(st '[.open, .section]')" '[true,"weather"]'

section "every setting: saved, and refused when invalid"
check "no file before a change" test ! -e "$cfg"
expect "language" "$(set_ language '"en"')" "ok"
expect "language option" "$(set_ language '"fr"')" "settings.error.option"
expect "reduced motion" "$(set_ accessibility.reducedMotion true)" "ok"
expect "reduced motion type" "$(set_ accessibility.reducedMotion '"yes"')" "settings.error.type"
expect "high contrast" "$(set_ accessibility.highContrast true)" "ok"
expect "weather off" "$(set_ weather.enabled false)" "ok"
expect "units" "$(set_ weather.units '"fahrenheit"')" "ok"
expect "units option" "$(set_ weather.units '"kelvin"')" "settings.error.option"
expect "auto locate" "$(set_ weather.autoLocate false)" "ok"
expect "city, trimmed" "$(set_ weather.city '"  Sant   Cugat  "')" "ok"
expect "city too long" "$(set_ weather.city "\"$(printf 'x%.0s' $(seq 101))\"")" "settings.error.tooLong"
expect "coordinates" "$(set_ weather.coordinates '"41.47, 2.08"')" "ok"
expect "bad coordinates" "$(set_ weather.coordinates '"95, 2"')" "settings.error.coordinates"
expect "battery alerts" "$(set_ power.alerts false)" "ok"
expect "low level" "$(set_ power.lowPercent 20)" "ok"
expect "low out of range" "$(set_ power.lowPercent 60)" "settings.error.range"
expect "critical not above low" "$(set_ power.criticalPercent 20)" "settings.error.criticalAboveLow"
expect "critical" "$(set_ power.criticalPercent 8)" "ok"
expect "low not below critical" "$(set_ power.lowPercent 8)" "settings.error.lowBelowCritical"
expect "cards off" "$(set_ notifications.popups false)" "ok"
expect "cards at once" "$(set_ notifications.maxCards 4)" "ok"
expect "cards out of range" "$(set_ notifications.maxCards 0)" "settings.error.range"
expect "schedule" "$(set_ notifications.dnd.scheduled true)" "ok"
expect "from" "$(set_ notifications.dnd.from '"22:30"')" "ok"
expect "bad time" "$(set_ notifications.dnd.to '"7:00"')" "settings.error.time"
expect "critical ones" "$(set_ notifications.dnd.allowCritical false)" "ok"
expect "exceptions, once each" "$(set_ notifications.dnd.exceptions ' ["Signal", "Signal", "Steam"]')" "ok"
expect "empty exception" "$(set_ notifications.dnd.exceptions ' [""]')" "settings.error.app"
expect "rules" "$(set_ notifications.rules ' [{"app": "Steam", "urgency": "low"}, {"app": "mail", "kind": "error"}]')" "ok"
expect "bad rule" "$(set_ notifications.rules ' [{"app": "Steam", "urgency": "loud"}]')" "settings.error.rule"
expect "not in the window" "$(set_ metrics.intervalMs 3000)" "settings.error.unknown"
expect "not JSON" "$(set_ language 'en')" "settings.error.json"
wait_for "written" saved_is .power.criticalPercent 8
expect "file holds the valid values" "$(saved '[.language, .accessibility, .weather, .power]')" \
    '["en",{"reducedMotion":true,"highContrast":true},{"enabled":false,"units":"fahrenheit","autoLocate":false,"city":"Sant Cugat","coordinates":"41.47, 2.08"},{"alerts":false,"lowPercent":20,"criticalPercent":8}]'

wait_for "notifications written" saved_is .notifications.rules '[{"app":"Steam","urgency":"low"},{"app":"mail","kind":"error"}]'
expect "notification settings in the file" "$(saved '[.notifications.popups, .notifications.maxCards, .notifications.dnd]')" \
    '[false,4,{"scheduled":true,"from":"22:30","allowCritical":false,"exceptions":["Signal","Steam"]}]'

section "bars and widgets"
ew() { ipc settings editWidget "$@"; }
ids() { ipc config get "bars.$1.widgets" | jq -c '[.[] | "\(.section):\(.id)"]'; }
expect "visibility" "$(set_ bars.left.visibility '"autohide"')" "ok"
expect "visibility option" "$(set_ bars.left.visibility '"sometimes"')" "settings.error.option"
expect "down past the end changes nothing" "$(ew top move clock ' 1')" "ok"
expect "move up across a section" "$(ew top move performance ' -1')" "ok"
expect "order" "$(ids top)" '["start:power","start:updates","center:workspaces","center:window-title","center:performance","end:audio","end:bluetooth","end:network","end:clock"]'
expect "add" "$(ew left add clock ' null')" "ok"
expect "add a second one" "$(ew left add clock ' null')" "ok"
expect "added with free ids" "$(ids left)" '["end:clock-2","end:clock-3"]'
expect "add a horizontal-only widget to a vertical bar" "$(ew left add window-title ' null')" "settings.error.widgetBar"
expect "hide" "$(ew left shown clock-2 ' false')" "ok"
expect "shared option is not the widget's" "$(ew left option clock-3 ' {"key": "format", "value": "HH:mm:ss"}')" "settings.error.unknown"
expect "shared option in its section" "$(set_ clock.format '"HH:mm:ss"')" "ok"
expect "option out of range" "$(ew top option window-title ' {"key": "maxWidth", "value": 5000}')" "settings.error.range"
expect "move to another bar" "$(ew left bar clock-3 ' "bottom"')" "ok"
expect "moved" "$(ipc config get bars.bottom.widgets | jq -c '.[-1]')" '{"type":"clock","id":"clock-3","section":"end"}'
expect "not to a bar it does not fit" "$(ew top bar window-title ' "right"')" "settings.error.widgetBar"
expect "remove" "$(ew bottom remove clock-3 ' null')" "ok"
expect "duplicate id refused" "$(set_ bars.left.widgets ' [{"type": "clock", "id": "media"}]')" "settings.error.widgetId"
expect "unknown type refused" "$(set_ bars.left.widgets ' [{"type": "nope", "id": "x"}]')" "settings.error.widget"
wait_for "bars written" saved_is '.bars.left.widgets' '[{"type":"clock","id":"clock-2","section":"end","enabled":false}]'
expect "bars in the file" "$(saved '[.bars.left.visibility, (.bars.bottom.widgets | length), (.bars.top.widgets | map(.id))]')" \
    '["autohide",1,["power","updates","workspaces","window-title","performance","audio","bluetooth","network","clock"]]'

section "search"
expect "follows the language, best first" "$(ipc settings search 'battery alerts' | jq -c '.[0]')" '{"section":"system","path":"power.alerts"}'
expect "options are searched" "$(ipc settings search fahrenheit)" '[{"section":"weather","path":"weather.units"}]'
expect "nothing" "$(ipc settings search zzzz)" "[]"
stop_shell

section "persistence across restart"
start_shell
wait_for "module active again" module_is active
expect "closed after restart" "$(st .open)" "false"
expect "kept" "$(ipc config get power.lowPercent 2>/dev/null || echo missing)" "20"
expect "bars kept" "$(ipc settings editWidget left shown clock-2 ' true') $(ipc config get bars.left.visibility)" 'ok "autohide"'
expect "Spanish again" "$(set_ language '"es"')" "ok"
expect "search in Spanish" "$(ipc settings search 'avisos de bateria' | jq -c '.[0]')" '{"section":"system","path":"power.alerts"}'

finish
