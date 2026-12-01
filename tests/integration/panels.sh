#!/usr/bin/env bash
# Integration test for services/panels/PanelService.qml, driven through its IPC
# handler on a headless shell with temporary XDG directories. Headless screens
# have no name, so the tests pass an explicit screen.

set -euo pipefail

TEST_NAME="panels"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

p() { ipc panels "$@"; }
closed='{"name":"","screen":"","mode":""}'
config_ready() { [[ "$(ipc config status)" == ready* ]]; }

start_shell
wait_for "shell ready" config_ready

section "initial state"
expect "nothing open" "$(p status)" "$closed"

section "open, toggle and close"
expect "open pinned" "$(p open clock TEST-1)" "ok"
expect "status after open" "$(p status)" '{"name":"clock","screen":"TEST-1","mode":"pinned"}'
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

finish
