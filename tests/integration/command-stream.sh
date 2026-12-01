#!/usr/bin/env bash
# Integration test for core/CommandStream.qml (P3-012): line delivery and
# truncation, stop on disable, restart with growing delay, missing program
# and invalid command. Runs headless through the probe module
# tests/modules/CommandStreamProbe.qml and its IPC target "streamprobe".

set -euo pipefail

TEST_NAME="command-stream"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

enable() { ipc streamprobe enable "$1" "$2"; }
field() { ipc streamprobe state "$1" | jq -c ".$2"; }
is() { [[ "$(field "$1" "$2")" == "$3" ]]; }
probe_active() { ipc modules list | jq -e '.[] | select(.name == "dev" and .status == "active")'; }
# The probe's own children, by parent pid.
child_count() { pgrep -c -P "$qs_pid" -f -- "$1" || true; }

start_shell MAO_SHELL_DEV_MODULE=tests/modules/CommandStreamProbe.qml MAO_SHELL_DEV_MODULE_KIND=global
wait_for "probe module active" probe_active

section "disabled by default"
expect "stopped" "$(field lines status)" '"stopped"'
expect "no process" "$(child_count 'sleep 60')" "0"

section "lines"
expect "enable" "$(enable lines true)" "ok"
wait_for "lines delivered in order, long line cut" is lines lines '["first","second","100 chars"]'
expect "running" "$(field lines status)" '"running"'
expect "started once" "$(field lines starts)" "1"
wait_for "one process" test "$(child_count 'sleep 60')" = 1
expect "disable" "$(enable lines false)" "ok"
wait_for "stopped on disable" is lines status '"stopped"'
wait_for "process gone" test "$(child_count 'sleep 60')" = 0
expect "not restarted after disable" "$(field lines restarts)" "0"

section "restart with backoff"
enable flap true >/dev/null
sleep 2.2
restarts="$(field flap restarts)"
# Delays 200, 400, 800, 800... ms: about 4 restarts in 2.2 s, never a tight loop.
check "restarted a bounded number of times ($restarts)" test "$restarts" -ge 3 -a "$restarts" -le 6
expect "exit warned once" "$(grep -c 'WARN mao.core.command: sh: exited (status 1), restarting' "$log")" "1"
enable flap false >/dev/null
wait_for "flap stopped" is flap status '"stopped"'
before="$(field flap restarts)"
sleep 1
expect "no restart after disable" "$(field flap restarts)" "$before"

section "missing program and invalid command"
enable missing true >/dev/null
wait_for "missing program unavailable" is missing status '"unavailable"'
expect "never started" "$(field missing starts)" "0"
check "missing program logged" grep -q 'mao.core.command: mao-shell-no-such-program: "mao-shell-no-such-program" is not installed' "$log"
enable invalid true >/dev/null
wait_for "invalid command is an error" is invalid status '"error"'

stop_shell
finish
