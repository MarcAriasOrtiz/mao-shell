#!/usr/bin/env bash
# Integration test for the custom launcher actions (P5-019), headless. The
# actions only touch files in the test's folder; xdg-open is a fake that
# records its arguments:
# - invalid actions and steps are left out (and logged), never run;
# - an action without confirmation runs its steps in order, a failing step
#   does not stop the next ones;
# - an action with confirmation runs only once accepted;
# - an unknown keyword is refused.

set -euo pipefail

TEST_NAME="action-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

mkdir -p "$tmp/bin"
cat >"$tmp/bin/xdg-open" <<SH
#!/bin/sh
printf '%s\n' "\$*" >>"$tmp/xdg-open.log"
SH
chmod +x "$tmp/bin/xdg-open"

panel() { ipc panels status | jq -c '.dialog > 0'; }
exists() { test -e "$1"; }

start_shell PATH="$tmp/bin:$PATH" MAO_SHELL_TEST_ACTIONS=1 MAO_SHELL_DEV_MODULE=tests/modules/ActionProbe.qml
wait_for "actions service up" bash -c "[[ \$(qs ipc --pid $qs_pid call actions list 2>/dev/null) == '[]' ]]"

section "configuration"
actions=$(jq -cn --arg t "$tmp" '[
  { name: "Touch", keyword: "touch", confirm: false, icon: "terminal",
    steps: [ { type: "app", id: "no-such-app.desktop" },
             { type: "command", command: ["touch", ($t + "/one")] },
             { type: "command", command: ["touch", ($t + "/two")] } ] },
  { name: "Ask", keyword: "ask", description: "Asks first",
    steps: [ { type: "command", command: ["touch", ($t + "/asked")] },
             { type: "open", target: ($t + "/doc.txt") } ] },
  { name: "Bad", keyword: "Bad Keyword", steps: [ { type: "command", command: ["touch", ($t + "/bad")] } ] },
  { name: "Shell", keyword: "shell", steps: [ { type: "shell", line: ("touch " + $t + "/shell") } ] }
]')
expect "saved" "$(ipc config set launcher.actions " $actions")" "ok"
wait_for "valid ones listed" bash -c "[[ \$(qs ipc --pid $qs_pid call actions list | jq -c 'map([.keyword, .confirm, (.steps | length)])') == '[[\"touch\",false,3],[\"ask\",true,2]]' ]]"
check "invalid ones logged" grep -q 'launcher.actions: action "shell", step 1: unknown step type' "$log"

section "without confirmation"
expect "runs" "$(ipc actions run touch)" "ok"
wait_for "steps after a failing one run" bash -c "test -e '$tmp/one' && test -e '$tmp/two'"
check "failing step logged" grep -q '"touch" step 1 (app) failed' "$log"

section "with confirmation"
# Headless there is no focused monitor: a panel gives the dialog its monitor.
ipc panels open dashboard TEST-1 >/dev/null
expect "asks" "$(ipc actions run ask; panel)" 'ok
true'
ipc panels back >/dev/null
sleep 0.5
expect "cancelled, nothing ran" "$(panel; test -e "$tmp/asked" && echo ran || echo none)" 'false
none'
ipc panels open dashboard TEST-1 >/dev/null
ipc actions run ask >/dev/null
expect "accepted" "$(ipc actionProbe accept)" "ok"
wait_for "command ran" exists "$tmp/asked"
wait_for "file opened" bash -c "grep -qx '$tmp/doc.txt' '$tmp/xdg-open.log'"

section "refused"
expect "unknown keyword" "$(ipc actions run nothing)" "actions.error.missing"
check "invalid action never ran" test ! -e "$tmp/bad"
check "shell step never ran" test ! -e "$tmp/shell"

finish
