#!/usr/bin/env bash
# Integration test for services/config/ConfigService.qml.
#
# Runs the real shell headless (QT_QPA_PLATFORM=offscreen, no Wayland or
# Hyprland connection) with a temporary XDG_CONFIG_HOME, and drives the service
# through its IPC handler. The user's real configuration is never touched.

set -euo pipefail

TEST_NAME="config-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

ipc_config() { ipc config "$@"; }
set_refused() { [[ "$(ipc_config set accessibility.reducedMotion true)" == error:* ]]; }
status_is() { [[ "$(ipc_config status)" == "$1"* ]]; }
get_is() { [[ "$(ipc_config get "$1")" == "$2" ]]; }

start_shell

section "missing user file"
wait_for "service becomes ready" status_is "ready"
expect "default value" "$(ipc_config get accessibility.reducedMotion)" "false"
check "no file created without changes" test ! -e "$cfg"

section "set"
expect "set valid value" "$(ipc_config set accessibility.reducedMotion true)" "ok"
expect "value applied" "$(ipc_config get accessibility.reducedMotion)" "true"
wait_for "file written" test -s "$cfg"
expect "file contains only the override" "$(jq -c . "$cfg")" '{"accessibility":{"reducedMotion":true},"version":4}'
expect "unknown setting rejected" "$(ipc_config set nope 1)" 'error: unknown setting "nope"'
expect "wrong type rejected" "$(ipc_config set accessibility.highContrast '"yes"')" 'error: "accessibility.highContrast" expects boolean, got string'
expect "group rejected" "$(ipc_config set accessibility '{}')" 'error: "accessibility" is a group, set its settings individually'

saves_before="$(grep -c 'mao.services.config: saved' "$log" || true)"
ipc_config set accessibility.highContrast true >/dev/null
ipc_config set accessibility.highContrast false >/dev/null
ipc_config set accessibility.highContrast true >/dev/null
sleep 1
saves_after="$(grep -c 'mao.services.config: saved' "$log" || true)"
expect "three quick sets write once" "$((saves_after - saves_before))" "1"
expect "last value wins" "$(jq -c .accessibility.highContrast "$cfg")" "true"

section "external edits"
printf '{ "version": 1, "accessibility": { "highContrast": true }, "extra": 1 }\n' >"$cfg"
wait_for "external edit picked up" get_is accessibility.highContrast "true"
expect "removed override returns to default" "$(ipc_config get accessibility.reducedMotion)" "false"
expect "unknown key does not degrade" "$(ipc_config status)" "ready"
expect "set keeps unknown keys" "$(ipc_config set accessibility.reducedMotion true)" "ok"
wait_for "unknown key kept in file" bash -c "jq -e '.extra == 1 and .accessibility.reducedMotion == true' '$cfg'"

section "migration 1 -> 4"
printf '{ "version": 1, "bars": { "top": { "widgets": [{ "type": "clock", "id": "c", "settings": { "format": "hh:mm" } }] } } }\n' >"$cfg"
wait_for "widget option lifted" get_is clock.format '"hh:mm"'
expect "migrated file written on the next change" "$(ipc_config set accessibility.highContrast true)" "ok"
wait_for "file migrated" bash -c "jq -e '.version == 4 and .clock.format == \"hh:mm\" and (.bars.top.widgets[0] | has(\"settings\") | not)' '$cfg'"
expect "version 1 kept as a backup" "$(jq -c .version "$cfg.v1.bak")" "1"

section "migration 2 -> 4"
printf '{ "version": 2, "dashboard": { "tiles": [{ "type": "clock", "w": 1, "h": 1 }], "header": false, "width": 800 } }\n' >"$cfg"
wait_for "dashboard tiles read from the General page" get_is dashboard.pages '[{"id":"general","tiles":[{"type":"clock","w":1,"h":1}],"header":false}]'
expect "migrated file written on the next change" "$(ipc_config set accessibility.highContrast true)" "ok"
wait_for "file migrated" bash -c "jq -e '.version == 4 and .dashboard.pages[0].id == \"general\" and .dashboard.width == 800 and (.dashboard | has(\"tiles\") or has(\"header\") | not)' '$cfg'"
expect "version 2 kept as a backup" "$(jq -c .version "$cfg.v2.bak")" "2"

section "migration 3 -> 4"
printf '{ "version": 3, "dashboard": { "background": "transparent", "width": 700 } }\n' >"$cfg"
wait_for "transparent cards read as a Custom profile" get_is appearance.profile '"custom"'
expect "migrated file written on the next change" "$(ipc_config set accessibility.highContrast true)" "ok"
wait_for "file migrated" bash -c "jq -e '.version == 4 and .appearance.custom.cards == \"transparent\" and .dashboard.width == 700 and (.dashboard | has(\"background\") | not)' '$cfg'"
expect "version 3 kept as a backup" "$(jq -c .version "$cfg.v3.bak")" "3"

section "invalid values"
printf '{ "version": 1, "accessibility": { "reducedMotion": "on", "highContrast": true } }\n' >"$cfg"
wait_for "wrong type degrades" status_is "degraded"
expect "wrong type falls back to default" "$(ipc_config get accessibility.reducedMotion)" "false"
expect "valid sibling kept" "$(ipc_config get accessibility.highContrast)" "true"

section "corrupt file"
printf '{ "version": 1, ' >"$cfg"
wait_for "corrupt file degrades" status_is "degraded"
expect "defaults in use" "$(ipc_config get accessibility.highContrast)" "false"
check "set refused on corrupt file" set_refused
sleep 0.5
expect "corrupt file left untouched" "$(cat "$cfg")" '{ "version": 1, '

section "unsupported versions"
printf '{ "version": 99 }\n' >"$cfg"
wait_for "newer version degrades" bash -c "qs ipc --pid $qs_pid call config status | grep -q 'newer than supported'"
check "set refused on newer version" set_refused
printf '{ "version": 0 }\n' >"$cfg"
wait_for "missing migration degrades" bash -c "qs ipc --pid $qs_pid call config status | grep -q 'no migration from version 0'"

section "recovery"
rm -f "$cfg"
wait_for "deleting the file returns to ready" status_is "ready"

finish
