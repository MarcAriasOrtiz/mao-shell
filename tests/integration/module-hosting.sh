#!/usr/bin/env bash
# Integration test for module hosting (core/moduleRegistry.js, ModuleLoader,
# ScreenScope): the development module runs as a "global" and as a "screen"
# module, and `modules.disabled` starts and stops it live.
#
# Runs the real shell headless with temporary XDG directories. The probe module
# (tests/modules/ProbeModule.qml) logs when it starts and stops. Registered
# modules that need Wayland (the bar) fail headless; that failure is isolated
# and also checked here.

set -euo pipefail

TEST_NAME="module-hosting"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

probe="tests/modules/ProbeModule.qml"

modules_json() { ipc modules list; }
# dev_statuses: sorted, comma-separated statuses of the dev module instances.
dev_statuses() { modules_json | jq -r '[.[] | select(.name == "dev" or (.name | startswith("dev@"))) | .status] | sort | join(",")'; }
statuses_are() { [[ "$(dev_statuses)" == "$1" ]]; }
log_count() { grep -c "$1" "$log" || true; }
config_ready() { [[ "$(ipc config status)" == ready* ]]; }
# `qs ipc` parses an argument that starts with "[" as a list, so JSON arrays
# are passed with a leading space (still valid JSON).

section "global module disabled in the config before startup"
mkdir -p "$(dirname "$cfg")"
printf '{ "version": 1, "modules": { "disabled": ["dev"] } }\n' >"$cfg"
start_shell MAO_SHELL_DEV_MODULE="$probe" MAO_SHELL_DEV_MODULE_KIND=global
wait_for "config ready" config_ready
wait_for "dev module reported disabled" statuses_are "disabled"
sleep 0.5
expect "probe never started" "$(log_count 'probe started')" "0"

section "enable and disable live"
expect "enable through config" "$(ipc config set modules.disabled ' []')" "ok"
wait_for "dev module active" statuses_are "active"
expect "probe started once" "$(log_count 'probe started')" "1"
expect "disable through config" "$(ipc config set modules.disabled ' ["dev"]')" "ok"
wait_for "dev module disabled again" statuses_are "disabled"
expect "probe stopped once" "$(log_count 'probe stopped')" "1"
stop_shell
rm -f "$cfg"

section "screen module: one instance per screen"
start_shell MAO_SHELL_DEV_MODULE="$probe" MAO_SHELL_DEV_MODULE_KIND=screen
wait_for "config ready" config_ready
screens="$(ipc screens count)"
check "at least one screen" test "$screens" -ge 1
expected_active="$(printf 'active%.0s,' $(seq 1 "$screens"))"
expected_active="${expected_active%,}"
wait_for "one active instance per screen" statuses_are "$expected_active"
expect "probe got its screen scope" "$(log_count 'probe started on "')" "$screens"
expect "instance names carry the screen" \
    "$(modules_json | jq -r '[.[] | select(.name | startswith("dev@")) | (.name == "dev@" + .screen)] | all')" "true"

section "screen module toggled live"
ipc config set modules.disabled ' ["dev"]' >/dev/null
expected_disabled="${expected_active//active/disabled}"
wait_for "every instance disabled" statuses_are "$expected_disabled"
expect "every probe stopped" "$(log_count 'probe stopped')" "$screens"
ipc config set modules.disabled ' []' >/dev/null
wait_for "every instance active again" statuses_are "$expected_active"

section "invalid modules.disabled entries"
ipc config set modules.disabled ' ["nope", 3]' >/dev/null
wait_for "unknown name logged" grep -q 'modules.disabled: unknown module "nope"' "$log"
wait_for "non-string item logged" grep -q 'modules.disabled: ignoring non-string item 3' "$log"
expect "dev module still active" "$(dev_statuses)" "$expected_active"
expect "path in config rejected" "$(ipc config set modules.path '"x.qml"')" 'error: unknown setting "modules.path"'

section "headless failure of a Wayland module is isolated"
expect "bar failed without a PanelWindow backend" \
    "$(modules_json | jq -r '[.[] | select(.name | startswith("bar@")) | .status] | unique | join(",")')" "failed"
expect "dev module unaffected" "$(dev_statuses)" "$expected_active"

section "invalid development module"
stop_shell
start_shell MAO_SHELL_DEV_MODULE="../outside.qml"
wait_for "config ready" config_ready
wait_for "invalid path logged" grep -q 'ignoring development module' "$log"
expect "no dev module loaded" "$(modules_json | jq '[.[] | select(.name | startswith("dev"))] | length')" "0"

finish
