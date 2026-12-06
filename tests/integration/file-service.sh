#!/usr/bin/env bash
# Integration test for services/files/FileService.qml (P4-005), headless, on
# a temporary home directory (MAO_SHELL_FILES_ROOT) with hostile file names.
# xdg-open is a fake that records its arguments, so nothing is opened.
#
# - substring, fuzzy, path and hidden-file matches, best first;
# - glob characters and shell text in queries and names stay literal;
# - only the latest of several quick queries is answered;
# - only a current result can be opened, as one argument;
# - file names are never logged.
#
# Single-quoted $(...) below is meant literally: it is the hostile text.
# shellcheck disable=SC2016

set -euo pipefail

TEST_NAME="file-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

bin="$tmp/bin" root="$tmp/home" opened="$tmp/opened"
mkdir -p "$bin" "$root/.config/hypr" "$root/Docs/sub dir" "$root/Many"
for tool in qs sh find head; do ln -s "$(command -v "$tool")" "$bin/$tool"; done
cat >"$bin/xdg-open" <<EOS
#!/bin/sh
[ "\$1" = "--version" ] && { echo "xdg-open 1.0"; exit 0; }
printf '%s\n' "\$#" "\$@" >"$opened"
EOS
chmod +x "$bin/xdg-open"
touch "$root/.bashrc" "$root/Docs/notes.txt" "$root/Docs/sub dir/\$(touch PWNED).txt" "$root/Docs/-rf" \
    "$root/Docs/star*[x].md" "$root/Docs/quote\"'s.txt" "$root/.config/hypr/hyprland.lua" "$root/Docs/n-o-t-e-s.md"
touch "$root/Docs/new
line.txt"
for i in $(seq 1 300); do touch "$root/Many/note-$i.md"; done

start_shell PATH="$bin" MAO_SHELL_FILES_ROOT="$root"
res() { ipc files results | jq -c "$1"; }
is() { [[ "$(res "$1")" == "$2" ]]; }
search() { ipc files search "$1" >/dev/null; wait_for "search \"$1\"" is '[.status, .query]' "[\"ready\",$(jq -cn --arg q "$1" '$q')]"; }
names() { res '[.results[] | .name]'; }

section "matching"
wait_for "service up" is .status '"idle"'
ipc files search "x" >/dev/null
expect "one letter is not searched" "$(res .status)" '"idle"'
search "notes"
expect "substring first, then fuzzy" "$(res '[.results[0:1][] | .name], (.results | map(.name) | index("n-o-t-e-s.md") > 0)')" $'["notes.txt"]\ntrue'
expect "folder shown from home" "$(res '.results[0].dir')" '"~/Docs"'
search "note-"
expect "bounded results" "$(res '.results | length')" "50"
search "bashrc"
expect "hidden files" "$(names)" '[".bashrc"]'
search "hypr/hyprland"
expect "by path" "$(res '[.results[] | .path | sub(".*/home/"; "")]')" '[".config/hypr/hyprland.lua"]'

section "hostile names and queries"
search '*[x]'
expect "glob characters are literal" "$(names)" '["star*[x].md"]'
search '$(touch'
expect "shell text is literal" "$(names)" '["$(touch PWNED).txt"]'
check "nothing ran" test ! -e "$root/PWNED" -a ! -e "$tmp/PWNED"
# A leading space keeps qs from reading it as an option; the service trims it.
ipc files search " -rf" >/dev/null
wait_for "search -rf" is '[.status, .query]' '["ready","-rf"]'
expect "a name like an option" "$(names)" '["-rf"]'
search "line.txt"
expect "a name with a newline" "$(res '.results[0].name')" '"new\nline.txt"'

section "only the latest query"
ipc files search "notes" >/dev/null
ipc files search "quote" >/dev/null
ipc files search "star" >/dev/null
wait_for "latest answered" is '[.status, .query]' '["ready","star"]'
expect "its results" "$(names)" '["star*[x].md"]'

section "opening"
search '$(touch'
path="$(ipc files results | jq -r '.results[0].path')"
expect "open a result" "$(ipc files open "$path")" "ok"
wait_for "xdg-open called" test -s "$opened"
expect "one argument, the absolute path" "$(cat "$opened")" "1
$root/Docs/sub dir/\$(touch PWNED).txt"
expect "not a result" "$(ipc files open /etc/passwd)" "launcher.files.error.notResult"
check "nothing ran" test ! -e "$root/PWNED"

section "privacy"
check "no file names in the log" bash -c "! grep -q -e 'notes.txt' -e 'PWNED' -e 'hyprland.lua' '$log'"

finish
