#!/usr/bin/env bash
# Integration test for services/layout/LayoutService.qml (P4-021), headless
# with a temporary configuration:
#
# - save, rename, duplicate, update; names validated;
# - apply a profile and the default layout, without asking while the current
#   layout is saved;
# - with an unsaved layout, applying and restoring ask first: headless there is
#   no confirmation, so nothing changes; deleting always asks;
# - corrupt profiles written by hand into the configuration are listed as
#   invalid and never applied; the bars stay as they were.

# Single-quoted $(...) below is meant literally: it is a hostile name.
# shellcheck disable=SC2016

set -euo pipefail

TEST_NAME="layout-profiles"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

ls_() { ipc layouts list | jq -c "$1"; }
top() { ipc config get bars.top.widgets | jq -c '[.[].id]'; }

start_shell
wait_for "started" bash -c "qs ipc --pid $qs_pid call layouts list >/dev/null 2>&1"

section "save and edit"
expect "nothing saved at start" "$(ls_ '[.profiles, .unsaved, .active]')" '[[],false,""]'
expect "save the default" "$(ipc layouts save ' Diario ')" "ok"
expect "listed, in use" "$(ls_ '.profiles')" '[{"name":"Diario","valid":true,"active":true,"current":true}]'
expect "empty name refused" "$(ipc layouts save '  ')" "layout.error.noName"
expect "same name refused" "$(ipc layouts save diario)" "layout.error.exists"
expect "long name refused" "$(ipc layouts save "$(printf 'x%.0s' {1..41})")" "layout.error.longName"
expect "a hostile name is data" "$(ipc layouts save '$(touch PWNED)')" "ok"
check "nothing ran" test ! -e PWNED -a ! -e "$tmp/PWNED"
expect "rename" "$(ipc layouts rename '$(touch PWNED)' Juegos)" "ok"
expect "duplicate" "$(ipc layouts duplicate Juegos)" "ok"
expect "names" "$(ls_ '[.profiles[].name]')" '["Diario","Juegos","Juegos 2"]'

section "apply"
ipc editmode enter >/dev/null
ipc editmode place top clock left start "" >/dev/null
ipc editmode leave >/dev/null
expect "the change is unsaved" "$(ls_ .unsaved)" "true"
expect "in use, changed" "$(ls_ '.profiles[1] | [.name, .active, .current]')" '["Juegos",true,false]'
expect "apply asks first: refused headless" "$(ipc layouts apply Diario)" "layout.error.confirm"
expect "default asks first too" "$(ipc layouts restoreDefault)" "layout.error.confirm"
expect "bars unchanged" "$(ipc config get bars.left.widgets | jq -c '[.[].id]')" '["clock"]'
expect "save it" "$(ipc layouts save Reloj)" "ok"
expect "now saved" "$(ls_ .unsaved)" "false"
expect "apply without asking" "$(ipc layouts apply diario)" "ok"
expect "bars back" "$(ipc config get bars.left.widgets)" "[]"
expect "clock on top again" "$(top | jq -c 'index("clock") != null')" "true"
expect "active" "$(ls_ .active)" '"Diario"'
expect "apply the other" "$(ipc layouts apply Reloj)" "ok"
expect "clock on the left" "$(ipc config get bars.left.widgets | jq -c '[.[].id]')" '["clock"]'
expect "restore the default" "$(ipc layouts restoreDefault)" "ok"
expect "default bars" "$(ipc config get bars.left.widgets)" "[]"
expect "none active" "$(ls_ .active)" '""'
expect "update" "$(ipc layouts update Reloj)" "ok"
expect "Reloj is now the default" "$(ls_ '[.profiles[] | select(.name == "Reloj") | .current]')" "[true]"
expect "unknown profile" "$(ipc layouts apply Nada)" "layout.error.notFound"

section "delete asks first"
expect "headless: refused" "$(ipc layouts remove Juegos)" "layout.error.confirm"
expect "kept" "$(ls_ '.profiles | length')" "4"
wait_for "config written" bash -c "[[ \$(jq '.layouts.profiles | length' '$cfg' 2>/dev/null) == 4 ]]"
stop_shell

section "corrupt profiles"
jq '.layouts.profiles += [
    {"name": "Tipo raro", "bars": {"top": {"visibility": "always", "widgets": [{"type": "nope"}]}, "bottom": {"visibility": "always", "widgets": []}, "left": {"visibility": "always", "widgets": []}, "right": {"visibility": "always", "widgets": []}}},
    {"name": "Sin barras", "bars": 3},
    {"name": "Visibilidad", "bars": {"top": {"visibility": "nunca", "widgets": []}, "bottom": {"visibility": "always", "widgets": []}, "left": {"visibility": "always", "widgets": []}, "right": {"visibility": "always", "widgets": []}}},
    {"name": 7},
    "texto"
]' "$cfg" >"$cfg.new" && mv "$cfg.new" "$cfg"
start_shell
wait_for "started again" bash -c "qs ipc --pid $qs_pid call layouts list >/dev/null 2>&1"
expect "listed as invalid" "$(ls_ '[.profiles[] | "\(.name):\(.valid)"]')" \
    '["Diario:true","Juegos:true","Juegos 2:true","Reloj:true","Tipo raro:false","Sin barras:false","Visibilidad:false"]'
before="$(ipc config get bars)"
for name in "Tipo raro" "Sin barras" "Visibilidad"; do
    expect "never applied: $name" "$(ipc layouts apply "$name")" "layout.error.invalid"
done
expect "bars unchanged" "$(ipc config get bars)" "$before"
expect "a valid one still applies" "$(ipc layouts apply Diario)" "ok"

finish
