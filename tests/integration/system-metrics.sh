#!/usr/bin/env bash
# Integration test for services/system/SystemMetricsService.qml (P3-004):
# no polling without consumers, readings while acquired, polling stops after
# release, and the configured interval is applied. GPU and temperatures depend
# on the machine, so they must be "ready" or "unavailable", never "error".

set -euo pipefail

TEST_NAME="system-metrics"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

snap() { ipc metrics snapshot | jq -r "$1"; }
is() { [[ "$(snap "$1")" == "$2" ]]; }
known() { [[ "$(snap "$1")" == ready || "$(snap "$1")" == unavailable ]]; }

mkdir -p "$(dirname "$cfg")"
printf '{ "version": 1, "metrics": { "intervalMs": 1000 } }\n' >"$cfg"
start_shell
wait_for "service answers" is .active false

section "idle without consumers"
sleep 1.5
expect "no polling" "$(snap .polls)" "0"
expect "cpu not read" "$(snap .cpu.status)" "idle"
expect "gpu not run" "$(grep -c 'nvidia-smi: ' "$log" || true)" "0"

section "acquired"
expect "acquire" "$(ipc metrics acquire test)" "ok"
wait_for "cpu ready" is .cpu.status ready
check "cpu usage between 0 and 100" jq -e '.cpu.usage >= 0 and .cpu.usage <= 100' <<<"$(ipc metrics snapshot)"
wait_for "memory ready" is .memory.status ready
check "memory used below total" jq -e '.memory.value.usedKb > 0 and .memory.value.usedKb < .memory.value.totalKb' <<<"$(ipc metrics snapshot)"
wait_for "gpu ready or unavailable" known .gpu.status
wait_for "temperatures ready or unavailable" known .temperatures.status
check "temperatures plausible" jq -e '[.temperatures.sensors[].celsius | select(. != null)] | all(. > 0 and . < 120)' <<<"$(ipc metrics snapshot)"
expect "acquire twice is one consumer" "$(ipc metrics acquire test)" "ok"
sleep 3
polls="$(snap .polls)"
check "polling at about 1 s ($polls ticks in about 3 s)" test "$polls" -ge 3 -a "$polls" -le 6

section "released"
expect "release" "$(ipc metrics release test)" "ok"
wait_for "inactive" is .active false
before="$(snap .polls)"
gpu_before="$(grep -c 'nvidia-smi: ' "$log" || true)"
sleep 2.5
expect "no polling after release" "$(snap .polls)" "$before"
expect "no gpu run after release" "$(grep -c 'nvidia-smi: ' "$log" || true)" "$gpu_before"

stop_shell

section "without nvidia-smi"
# A PATH with only what the shell needs, so nvidia-smi is missing.
mkdir -p "$tmp/bin"
for tool in qs sh grep; do ln -s "$(command -v "$tool")" "$tmp/bin/$tool"; done
mv "$log" "$log.first"
start_shell PATH="$tmp/bin"
wait_for "service answers" is .active false
expect "acquire" "$(ipc metrics acquire test)" "ok"
wait_for "gpu unavailable" is .gpu.status unavailable
wait_for "cpu still ready" is .cpu.status ready
sleep 2.5
expect "missing nvidia-smi logged once, not retried" "$(grep -c '"nvidia-smi" is not installed' "$log")" "1"
expect "no gpu entries" "$(snap '.gpu.gpus | length')" "0"
stop_shell
finish
