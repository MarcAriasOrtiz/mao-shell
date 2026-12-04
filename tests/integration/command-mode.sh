#!/usr/bin/env bash
# Integration test for services/applications/CommandModeService.qml (P4-006),
# headless. The shell's PATH holds only qs, sh and fake versions of the
# allowed commands, which record their arguments, so nothing real runs.
#
# - an allowed command runs without a shell: arguments arrive as typed and
#   nothing is expanded; output, errors and exit codes are kept, escape
#   sequences removed;
# - ping gets "-c 4" when no count is given;
# - refused and missing commands are explained, and never run;
# - a running command can be stopped, and only one runs at a time;
# - history and the built-ins clear and help.
#
# Single-quoted $HOME below is meant literally: it must not be expanded.
# shellcheck disable=SC2016

set -euo pipefail

TEST_NAME="command-mode"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

bin="$tmp/bin" calls="$tmp/calls"
mkdir -p "$bin" "$calls"
for tool in qs sh sleep; do ln -s "$(command -v "$tool")" "$bin/$tool"; done
fake() {
    cat >"$bin/$1" <<EOS
#!/bin/sh
printf '%s\n' "\$@" >"$calls/$1"
$2
EOS
    chmod +x "$bin/$1"
}
fake uptime 'printf "\033[1;32m up 3 days\033[0m\n"'
fake date 'echo "date: invalid date" >&2; exit 3'
fake ping 'echo "PING ok"'
fake df 'exec sleep 30'
# A program the shell itself never runs, to prove a refused one never starts.
fake dd 'echo copied'

start_shell PATH="$bin"
entries() { ipc commands entries | jq -c "$1"; }
last_is() { [[ "$(entries ".[-1].$1")" == "$2" ]]; }
wait_for "service up" bash -c "qs ipc --pid $qs_pid call commands entries >/dev/null 2>&1"

section "allowed commands"
expect "run" "$(ipc commands run "uptime -p")" "ok"
wait_for "finished" last_is outcome '"ok"'
expect "output without escape sequences" "$(entries '.[-1].stdout')" '" up 3 days\n"'
expect "exit code" "$(entries '.[-1].exitCode')" "0"
expect "arguments as typed" "$(cat "$calls/uptime")" "-p"
expect "error output and exit code" "$(ipc commands run 'date "+%H $HOME"')" "ok"
wait_for "date finished" last_is outcome '"failed"'
expect "kept" "$(entries '.[-1] | [.stderr, .exitCode]')" '["date: invalid date\n",3]'
expect "nothing expanded" "$(cat "$calls/date")" '+%H $HOME'
expect "ping" "$(ipc commands run "ping example.org")" "ok"
wait_for "ping finished" last_is outcome '"ok"'
expect "count added" "$(cat "$calls/ping" | tr '\n' ' ')" "-c 4 example.org "

section "refused"
expect "not allowed" "$(ipc commands run "dd if=/dev/zero of=/dev/sda")" "launcher.cmd.refused.notAllowed"
check "never ran" test ! -e "$calls/dd"
expect "explained" "$(entries '.[-1] | [.outcome, .detail]')" '["refused","dd"]'
expect "interactive" "$(ipc commands run "top")" "launcher.cmd.refused.interactive"
expect "an option" "$(ipc commands run "date -s 2020-01-01")" "launcher.cmd.refused.option"
expect "a chained command" "$(ipc commands run "uptime; dd x")" "launcher.cmd.refused.notAllowed"
check "still never ran" test ! -e "$calls/dd"
expect "not installed" "$(ipc commands run "whoami")" "ok"
wait_for "reported" last_is outcome '"unavailable"'

section "stopping"
expect "start a long one" "$(ipc commands run "df -h")" "ok"
wait_for "running" last_is outcome '"running"'
expect "one at a time" "$(ipc commands run "uptime")" "launcher.cmd.busy"
ipc commands cancel >/dev/null
wait_for "stopped" last_is outcome '"cancelled"'

section "built-ins"
ipc commands run "help" >/dev/null
expect "help lists the allowed commands" "$(entries '.[-1].stdout | test("uptime") and test("ping") and (test("dd") | not)')" "true"
ipc commands run "clear" >/dev/null
expect "clear empties the output" "$(entries 'length')" "0"

finish
