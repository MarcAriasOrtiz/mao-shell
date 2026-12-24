#!/usr/bin/env bash
# Integration test for services/layout/EditModeService.qml (P4-020),
# headless with a temporary configuration and the default bars:
#
# - edits are refused outside edit mode; entering and leaving;
# - selection in Tab order, unknown widgets refused;
# - drag-and-drop (place): inside a bar, to another bar, and refused on a bar
#   the widget does not fit, with nothing saved;
# - remove and undo, the undo refused once its id is used again;
# - leaving clears the selection and the undo.

set -euo pipefail

TEST_NAME="edit-mode"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

st() { ipc editmode status | jq -c "$1"; }
bar() { ipc config get "bars.$1.widgets" | jq -c '[.[] | "\(.section):\(.id)" + (if .enabled == false then "-" else "" end)]'; }

start_shell
wait_for "started" bash -c "qs ipc --pid $qs_pid call editmode status >/dev/null 2>&1"

section "outside edit mode"
expect "off at start" "$(st .active)" "false"
expect "edits refused" "$(ipc editmode place top clock top start '')" "edit.error.inactive"
check "nothing saved" test ! -e "$cfg"

section "enter and select"
expect "toggle on" "$(ipc editmode toggle)" "on"
expect "select a widget" "$(ipc editmode select top clock)" "ok"
expect "selected" "$(st .selected)" '{"edge":"top","id":"clock","type":"clock"}'
expect "unknown widget refused" "$(ipc editmode select left clock)" "edit.error.none"
expect "selection kept" "$(st .selected.id)" '"clock"'

section "drag-and-drop"
expect "inside its bar" "$(ipc editmode place top clock top start updates)" "ok"
expect "placed before updates" "$(bar top | jq -c '.[0:3]')" '["start:power","start:clock","start:updates"]'
expect "to another bar" "$(ipc editmode place top clock left center '')" "ok"
expect "left bar" "$(bar left)" '["center:clock"]'
expect "gone from the top bar" "$(bar top | jq -c 'map(select(test("clock"))) | length')" "0"
expect "selection follows it" "$(st .selected.edge)" '"left"'
before="$(ipc config get bars)"
expect "a bar it does not fit" "$(ipc editmode place top window-title right end '')" "settings.error.widgetBar"
expect "nothing changed" "$(ipc config get bars)" "$before"
expect "message kept" "$(st .message)" '"settings.error.widgetBar"'

section "remove and undo"
ipc editmode select top network >/dev/null
expect "remove" "$(ipc editmode remove)" "ok"
expect "removed" "$(bar top | jq -c 'map(select(test("network"))) | length')" "0"
expect "undo offered" "$(st .undo)" '"network"'
expect "the next one selected" "$(st .selected.id)" '"media"'
expect "undo" "$(ipc editmode undo)" "ok"
expect "back in its place" "$(bar top | jq -c '.[-2:]')" '["end:bluetooth","end:network"]'
expect "selected again" "$(st .selected.id)" '"network"'
expect "nothing more to undo" "$(ipc editmode undo)" "edit.error.nothingToUndo"
ipc editmode remove >/dev/null
ipc settings editWidget top add network '""' >/dev/null
expect "id used again: undo refused" "$(ipc editmode undo)" "settings.error.widgetId"

section "leave"
expect "toggle off" "$(ipc editmode toggle)" "off"
expect "cleared" "$(st '[.active, .selected, .undo]')" '[false,null,""]'

finish
