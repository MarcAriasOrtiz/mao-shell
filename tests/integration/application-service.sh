#!/usr/bin/env bash
# Integration test for services/applications/ApplicationService.qml on a
# headless shell with temporary desktop entries only: no installed application
# is listed or launched. Launched programs record their arguments.

set -euo pipefail

TEST_NAME="application-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

a() { ipc applications "$@"; }
apps="$tmp/data/applications"
bin="$tmp/bin"
out="$tmp/out"
usage="$tmp/state/mao-shell/usage.json"
mkdir -p "$apps" "$bin" "$out"

# recorder NAME: a program that writes its arguments, one per line, and its
# directory.
recorder() {
    printf '#!/bin/sh\n{ printf "%%s\\n" "$@"; } >"%s/%s.tmp"\npwd >"%s/%s.pwd"\nmv "%s/%s.tmp" "%s/%s"\n' \
        "$out" "$1" "$out" "$1" "$out" "$1" "$out" "$1" >"$bin/$1"
    chmod +x "$bin/$1"
}
# entry ID NAME EXEC [LINES...]
entry() {
    local id="$1" name="$2" command="$3"; shift 3
    { printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\n' "$name" "$command"; printf '%s\n' "$@"; } >"$apps/$id.desktop"
}
for p in rec-alpha rec-args rec-term myterm; do recorder "$p"; done

entry alpha "Alpha" "$bin/rec-alpha"
entry args "Beta Args" "$bin/rec-args \"two words\" \"semi; touch $out/hacked\" \"\\\\\$(touch $out/hacked)\" %U" "Comment=Pruebas" "Path=$out"
entry term "Gamma Term" "$bin/rec-term one" "Terminal=true"
entry hidden "Hidden" "$bin/rec-alpha" "NoDisplay=true"

env_args=(XDG_DATA_HOME="$tmp/data" XDG_DATA_DIRS="$tmp/data-empty" TERMINAL="$bin/myterm")
ready() { [[ "$(a status | jq -r .status)" == ready && "$(a status | jq -r .count)" == "$1" ]]; }
start_shell "${env_args[@]}"
wait_for "entries listed, hidden left out" ready 3

section "search"
expect "by name at first" "$(a search '')" '["alpha","args","term"]'
expect "filters" "$(a search 'gam')" '["term"]'
expect "by description" "$(a search 'pruebas')" '["args"]'
expect "no match" "$(a search 'zzz')" '[]'
expect "terminal found" "$(a status | jq -r .terminal)" "$bin/myterm"

section "launch"
expect "unknown" "$(a launch nope)" "error: launcher.error.missing"
expect "hidden refused" "$(a launch hidden)" "error: launcher.error.missing"
expect "launch" "$(a launch args)" "ok"
wait_for "started" test -f "$out/rec-args"
expect "arguments kept apart" "$(cat "$out/rec-args")" "two words
semi; touch $out/hacked
\$(touch $out/hacked)"
expect "working directory" "$(cat "$out/rec-args.pwd")" "$out"
check "nothing was interpreted" test ! -e "$out/hacked"
expect "launch in terminal" "$(a launch term)" "ok"
wait_for "terminal started" test -f "$out/myterm"
expect "terminal arguments" "$(cat "$out/myterm")" "-e
$bin/rec-term
one"

section "usage"
a launch term >/dev/null
wait_for "counted" jq -e '.apps.term.count == 2 and .apps.args.count == 1' "$usage"
expect "most used first" "$(a search '')" '["term","args","alpha"]'
ipc config set usage.enabled false >/dev/null
a launch alpha >/dev/null
sleep 0.5
check "not counted when disabled" jq -e '.apps.alpha == null' "$usage"
stop_shell
start_shell "${env_args[@]}"
wait_for "restarted" ready 3
expect "kept after restart" "$(a search '')" '["term","args","alpha"]'

section "changes"
entry delta "Delta" "$bin/rec-alpha"
wait_for "new entry appears" ready 4
rm "$apps/delta.desktop"
wait_for "removed entry goes" ready 3
ipc config set applications.terminal '"missing-terminal"' >/dev/null
no_terminal() { [[ "$(a launch term)" == "error: launcher.error.terminal" ]]; }
wait_for "no terminal is an error" no_terminal
a clearUsage >/dev/null
expect "cleared" "$(a search '')" '["alpha","args","term"]'
wait_for "cleared on disk" jq -e '.apps == {}' "$usage"

section "invalid usage file"
stop_shell
echo broken >"$usage"
start_shell "${env_args[@]}"
wait_for "starts" ready 3
check "reported" grep -q "ignoring invalid usage file" "$log"

section "launcher surface"
expect "registered and opens" "$(ipc panels toggle launcher TEST-1; ipc panels status | jq -r .name)" "ok
launcher"

finish
