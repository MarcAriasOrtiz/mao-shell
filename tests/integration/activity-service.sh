#!/usr/bin/env bash
# Integration test for the activity profiles (P5-018), headless. The open
# windows are stood in for with the service's test hook; the profiles change
# the visual profile and Do Not Disturb, and run a launcher action that
# touches a file in the test's folder:
# - switching on a profile applies its parts and runs its action;
# - "None" puts back what was there before the first profile;
# - rules do nothing while off; on, an open application switches its
#   profile and closing it goes back; a manual switch wins over the rule;
# - an unknown profile is refused.

set -euo pipefail

TEST_NAME="activity-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

visual() { ipc config get appearance.profile; }
dnd() { ipc doNotDisturb status | jq -c .active; }
active() { ipc activity status | jq -c .active; }
state_is() { [[ "$(visual) $(dnd) $(active)" == "$1" ]]; }
apps() { ipc activity testApps " $1" >/dev/null; }

start_shell MAO_SHELL_TEST_ACTIVITY=1
wait_for "activity service up" bash -c "[[ \$(qs ipc --pid $qs_pid call activity list 2>/dev/null) == '[]' ]]"

section "profiles"
action=$(jq -cn --arg t "$tmp" '[{ name: "Mark", keyword: "mark", confirm: false, steps: [{ type: "command", command: ["touch", ($t + "/marked")] }] }]')
expect "action saved" "$(ipc config set launcher.actions " $action")" "ok"
profiles='[{"name":"Juego","icon":"gamepad","visual":"compact","dnd":"on","action":"mark"},{"name":"Trabajo","visual":"minimal","dnd":"off"},{"name":"Bad","visual":"custom"}]'
expect "profiles saved" "$(ipc config set activity.profiles " $profiles")" "ok"
wait_for "valid ones listed" bash -c "[[ \$(qs ipc --pid $qs_pid call activity list | jq -c 'map(.name)') == '[\"Juego\",\"Trabajo\"]' ]]"
check "invalid one logged" grep -q 'activity.profiles: profile "Bad"' "$log"
expect "before" "$(visual) $(dnd) $(active)" '"balanced" false ""'

section "switching"
expect "Juego" "$(ipc activity switchTo Juego)" "ok"
wait_for "Juego applied" state_is '"compact" true "Juego"'
wait_for "its action ran" test -e "$tmp/marked"
expect "state kept" "$(ipc config get activity.before | jq -c '[.saved, .visual, .dnd]')" '[true,"balanced","off"]'
ipc activity switchTo Trabajo >/dev/null
wait_for "Trabajo applied" state_is '"minimal" false "Trabajo"'
expect "state from before the first kept" "$(ipc config get activity.before | jq -c '[.visual, .dnd]')" '["balanced","off"]'
ipc activity switchTo "" >/dev/null
wait_for "none puts it back" state_is '"balanced" false ""'
expect "unknown refused" "$(ipc activity switchTo Nadie)" "activity.error.missing"

section "rules"
expect "rule saved, off" "$(ipc config set activity.rules ' [{"app":"steam","profile":"Juego","restore":true}]')" "ok"
apps '["steam"]'
sleep 0.5
expect "off: nothing" "$(active)" '""'
apps '[]'
ipc config set activity.rules ' [{"app":"steam","profile":"Juego","restore":true,"enabled":true}]' >/dev/null
apps '["kitty","steamwebhelper"]'
sleep 0.3
expect "other ids do not match" "$(active)" '""'
apps '["kitty","steam"]'
wait_for "open: switched on" state_is '"compact" true "Juego"'
apps '["kitty"]'
wait_for "closed: back" state_is '"balanced" false ""'

section "manual wins"
apps '["steam"]'
wait_for "switched on again" state_is '"compact" true "Juego"'
ipc activity switchTo Trabajo >/dev/null
wait_for "manual" state_is '"minimal" false "Trabajo"'
apps '[]'
sleep 0.5
expect "stays after closing" "$(active)" '"Trabajo"'

finish
