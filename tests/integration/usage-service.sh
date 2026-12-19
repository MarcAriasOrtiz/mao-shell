#!/usr/bin/env bash
# Integration test for the usage statistics (P5-020), headless:
# - launching an application, running a custom action and opening a panel
#   (pinned) are counted, written to $XDG_STATE_HOME/mao-shell/statistics.json
#   and read again by the next start;
# - the focused application's time is added (a stand-in focus through the
#   test hook), for the session (the shell's own without logind) and the
#   totals, and stops with no focus;
# - while locked (the test hook stands in for LockService) the time is a
#   break, not application time;
# - nothing is counted while usage.enabled is off;
# - clear empties the statistics and the launcher's own counts (usage.json).

set -euo pipefail

TEST_NAME="usage-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

stats="$tmp/state/mao-shell/statistics.json"
counts="$tmp/state/mao-shell/usage.json"
top() { ipc usage top "$1" all | jq -c 'map([.id, .count])'; }

# An application that does nothing, in a data folder of the test's own.
mkdir -p "$tmp/data/applications"
cat >"$tmp/data/applications/mao-usage-test.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Usage Test
Exec=true
DESKTOP

start_shell XDG_DATA_HOME="$tmp/data" MAO_SHELL_TEST_USAGE=1
wait_for "usage service up" bash -c "qs ipc --pid $qs_pid call usage status 2>/dev/null | jq -e '.status == \"ready\"' >/dev/null"

section "counting"
action='[{"name":"Mark","keyword":"mark","confirm":false,"steps":[{"type":"command","command":["true"]}]}]'
expect "action saved" "$(ipc config set launcher.actions " $action")" "ok"
wait_for "application found" bash -c "qs ipc --pid $qs_pid call applications search 'usage test' | grep -q mao-usage-test"
expect "launched" "$(ipc applications launch mao-usage-test)" "ok"
expect "launched again" "$(ipc applications launch mao-usage-test)" "ok"
expect "action run" "$(ipc actions run mark)" "ok"
ipc panels open dashboard OUT-1 >/dev/null
ipc panels open dashboard OUT-1 >/dev/null
ipc panels close >/dev/null
expect "applications" "$(top app)" '[["mao-usage-test",2]]'
expect "actions" "$(top action)" '[["custom:mark",1]]'
expect "panels: one open, the same open again not counted" "$(top panel)" '[["dashboard",1]]'
expect "last 7 days" "$(ipc usage top app 7 | jq -c 'map(.count)')" '[2]'
expect "unknown period" "$(ipc usage top app 365)" '[]'

section "screen time"
wait_for "session known" bash -c "qs ipc --pid $qs_pid call usage status | jq -e '.session and .sessionStart > 0' >/dev/null"
expect "focus" "$(ipc usage testFocus code)" "ok"
expect "in use" "$(ipc usage status | jq -r .inUse)" "code"
sleep 2.2
ipc usage testFocus "" >/dev/null
sleep 1.2
expect "time added" "$(ipc usage top time all | jq -c 'map(.id) == ["code"] and .[0].count >= 2 and .[0].count <= 4')" "true"
expect "in the session too" "$(ipc usage top time session | jq -c 'map(.id)')" '["code"]'
expect "app counts also for the session" "$(top app | jq -c 'length')" "1"
expect "session period of counts" "$(ipc usage top app session | jq -c 'map(.count)')" '[2]'

section "break"
ipc usage testFocus code >/dev/null
expect "locked" "$(ipc usage testRest true)" "ok"
expect "no application in use while locked" "$(ipc usage status | jq -c '[.inUse, .onBreak]')" '["",true]'
code_before=$(ipc usage top time all | jq '.[0].count')
sleep 2.2
expect "unlocked" "$(ipc usage testRest false)" "ok"
ipc usage testFocus "" >/dev/null
expect "break time added" "$(ipc usage top rest today | jq -c 'map(.id) == ["lock"] and .[0].count >= 2 and .[0].count <= 4')" "true"
expect "not as application time" "$(ipc usage top time all | jq '.[0].count')" "$code_before"

section "kept"
expect "written" "$(ipc usage flush)" "ok"
wait_for "file written" test -s "$stats"
check "only counts in the file" jq -e '.version == 1 and .total.app["mao-usage-test"] == 2' "$stats"
stop_shell
start_shell XDG_DATA_HOME="$tmp/data" MAO_SHELL_TEST_USAGE=1
wait_for "usage service up again" bash -c "qs ipc --pid $qs_pid call usage status 2>/dev/null | jq -e '.status == \"ready\"' >/dev/null"
expect "read at start" "$(top app)" '[["mao-usage-test",2]]'
wait_for "application found again" bash -c "qs ipc --pid $qs_pid call applications search 'usage test' | grep -q mao-usage-test"

section "off"
before_time=$(ipc usage top time all)
expect "turned off" "$(ipc config set usage.enabled false)" "ok"
ipc usage testFocus code >/dev/null
expect "nothing in use while off" "$(ipc usage status | jq -r .inUse)" ""
sleep 1.5
ipc usage flush >/dev/null
expect "no time while off" "$(ipc usage top time all)" "$before_time"
ipc usage testFocus "" >/dev/null
expect "launched while off" "$(ipc applications launch mao-usage-test)" "ok"
ipc panels open dashboard OUT-1 >/dev/null
expect "not counted" "$(top app) $(top panel)" '[["mao-usage-test",2]] [["dashboard",1]]'
ipc config set usage.enabled true >/dev/null

section "clear"
check "launcher counts exist" jq -e '.apps["mao-usage-test"].count >= 2' "$counts"
expect "cleared" "$(ipc usage clear)" "ok"
expect "statistics empty" "$(top app) $(top action) $(top panel) $(ipc usage top time all)" '[] [] [] []'
wait_for "launcher counts cleared" bash -c "jq -e '.apps == {}' '$counts' >/dev/null"
check "file emptied" jq -e '.total.app == {} and .days == {}' "$stats"

finish
