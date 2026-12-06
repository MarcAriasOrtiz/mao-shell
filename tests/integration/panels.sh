#!/usr/bin/env bash
# Integration test for services/panels/PanelService.qml, driven through its IPC
# handler on a headless shell with temporary XDG directories. Headless screens
# have no name, so the tests pass an explicit screen.

set -euo pipefail

TEST_NAME="panels"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

p() { ipc panels "$@"; }
closed='{"name":"","screen":"","mode":"","view":"","subpanels":[],"dialog":0}'
config_ready() { [[ "$(ipc config status)" == ready* ]]; }

start_shell MAO_SHELL_DEV_MODULE=tests/visual/SurfacesPreview.qml
wait_for "shell ready" config_ready

section "initial state"
expect "nothing open" "$(p status)" "$closed"

section "open, toggle and close"
expect "open pinned" "$(p open clock TEST-1)" "ok"
expect "status after open" "$(p status)" '{"name":"clock","screen":"TEST-1","mode":"pinned","view":"","subpanels":[],"dialog":0}'
expect "toggle same panel" "$(p toggle clock TEST-1)" "ok"
expect "toggle closes it" "$(p status)" "$closed"
expect "toggle opens it" "$(p toggle clock TEST-1)" "ok"
expect "another panel replaces it" "$(p open audio TEST-1)" "ok"
expect "only one panel open" "$(p status | jq -r .name)" "audio"
expect "close" "$(p close)" "ok"
expect "closed" "$(p status)" "$closed"

section "invalid input"
expect "invalid name rejected" "$(p open 'a b' TEST-1)" 'error: invalid panel name "a b"'
expect "invalid toggle rejected" "$(p toggle '' TEST-1)" 'error: invalid panel name ""'
expect "state unchanged" "$(p status)" "$closed"

section "views and subpanels"
subs() { p status | jq -r '.subpanels | join(" ")'; }
expect "no subpanel without a panel" "$(p subpanel wifi)" "error: not opened"
expect "open surface" "$(p open preview-lateral TEST-1)" "ok"
view_is() { [[ "$(p status | jq -r .view)" == "$1" ]]; }
wait_for "first view is shown" view_is dashboard
p subpanel wifi >/dev/null; p subpanel bluetooth >/dev/null
expect "two subpanels" "$(subs)" "wifi bluetooth"
p subpanel audio >/dev/null
expect "the oldest closes" "$(subs)" "bluetooth audio"
p subpanel unknown >/dev/null
subs_are() { [[ "$(subs)" == "$1" ]]; }
wait_for "unknown subpanel is dropped" subs_are "audio"
p back >/dev/null
expect "back closes the newest" "$(subs)" ""
p subpanel wifi >/dev/null
expect "another view" "$(p view control)" "ok"
expect "view change closes subpanels" "$(subs)" ""
p view unknown >/dev/null
wait_for "unknown view returns to the last one" view_is control
expect "back closes the panel" "$(p back; p status)" "ok
$closed"
p open preview-lateral TEST-1 >/dev/null
wait_for "last view is remembered" view_is control
p open preview-overlay TEST-1 >/dev/null
expect "one main surface" "$(p status | jq -r '.name + .view')" "preview-overlay"
p close >/dev/null

section "confirmation"
expect "no monitor, refused" "$(ipc surfaces confirm)" "0"
p open preview-lateral TEST-1 >/dev/null
expect "asked over the surface" "$(ipc surfaces confirm)" "1"
expect "one at a time" "$(ipc surfaces confirm)" "0"
expect "surface stays open" "$(p status | jq -r '.name + (.dialog | tostring)')" "preview-lateral1"
p back >/dev/null
expect "back cancels only the dialog" "$(p status | jq -r '.name + (.dialog | tostring)')" "preview-lateral0"
expect "answered once" "$(ipc surfaces last)" "1:false"
ipc surfaces confirm >/dev/null
p open preview-overlay TEST-1 >/dev/null
expect "another surface cancels it" "$(ipc surfaces last)" "1:false 2:false"
ipc surfaces confirm >/dev/null
p close >/dev/null
expect "closing cancels it" "$(ipc surfaces last)" "1:false 2:false 3:false"
expect "closed at the end" "$(p status)" "$closed"

finish
