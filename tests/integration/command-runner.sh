#!/usr/bin/env bash
# Integration test for core/CommandRunner.qml (P3-002): success, non-zero exit,
# timeout, SIGKILL after an ignored SIGTERM, cancel, missing binary, invalid
# command and overlap protection. Runs headless through the probe module
# tests/modules/CommandProbe.qml and its IPC target "commandprobe".

set -euo pipefail

TEST_NAME="command-runner"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

run_case() { ipc commandprobe run "$1"; }
field() { ipc commandprobe result "$1" | jq -r ".$2"; }
outcome_is() { [[ "$(field "$1" outcome)" == "$2" && "$(field "$1" status)" == idle ]]; }
runs_are() { [[ "$(field "$1" runs)" == "$2" ]]; }
status_is() { [[ "$(field "$1" status)" == "$2" ]]; }
probe_active() { ipc modules list | jq -e '.[] | select(.name == "dev" and .status == "active")'; }

start_shell MAO_SHELL_DEV_MODULE=tests/modules/CommandProbe.qml MAO_SHELL_DEV_MODULE_KIND=global
wait_for "probe module active" probe_active

section "success"
expect "ok starts" "$(run_case ok)" "started"
wait_for "ok finishes with outcome ok" outcome_is ok ok
expect "stdout captured" "$(field ok stdout)" "hello"
expect "exit code 0" "$(field ok exitCode)" "0"

section "input and lines"
expect "starts" "$(run_case input)" "started"
wait_for "finishes: stdin was closed" outcome_is input ok
# shellcheck disable=SC2016
expect "each line, the empty one too" "$(field input stdout)" '[one][][two ñ $(id)]'
expect "runs again with its input" "$(run_case input)" "started"
wait_for "finished again" runs_are input 2

section "non-zero exit"
expect "fail starts" "$(run_case fail)" "started"
wait_for "fail finishes with outcome failed" outcome_is fail failed
expect "exit code 3" "$(field fail exitCode)" "3"
expect "stderr captured" "$(field fail stderr)" "boom"
check "stderr excerpt logged" grep -qF 'WARN mao.core.command: sh: failed (exit 3): boom' "$log"
expect "fail runs again" "$(run_case fail)" "started"
wait_for "second failure finished" runs_are fail 2
expect "repeated failure warned once" "$(grep -c 'WARN mao.core.command: sh: failed' "$log")" "1"

section "timeout and overlap"
expect "slow starts" "$(run_case slow)" "started"
expect "overlapping run rejected" "$(run_case slow)" "rejected"
wait_for "slow times out" outcome_is slow timeout
expect "one run only" "$(field slow runs)" "1"
expect "stubborn starts" "$(run_case stubborn)" "started"
wait_for "stubborn killed after the grace period" outcome_is stubborn timeout
expect "stubborn exit is a kill" "$(field stubborn exitCode)" "9"

section "cancel"
expect "slow starts again" "$(run_case slow)" "started"
sleep 0.1
expect "cancel accepted" "$(ipc commandprobe cancel slow)" "ok"
wait_for "slow cancelled" outcome_is slow cancelled

section "missing binary"
expect "missing starts its lookup" "$(run_case missing)" "started"
wait_for "missing is unavailable" status_is missing unavailable
expect "missing never ran" "$(field missing runs)" "0"
expect "unavailable run rejected without retrying" "$(run_case missing)" "rejected"
expect "unavailable logged once" "$(grep -cF '"mao-shell-no-such-binary" is not installed' "$log")" "1"
expect "no Quickshell start failure" "$(grep -c 'Process failed to start' "$log" || true)" "0"

section "invalid command"
expect "invalid rejected" "$(run_case invalid)" "rejected"
expect "invalid status" "$(field invalid status)" "error"

stop_shell
finish
