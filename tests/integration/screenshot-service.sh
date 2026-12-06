#!/usr/bin/env bash
# Integration test for services/screenshot/ScreenshotService.qml (P4-022),
# headless, with a fake flameshot and a fake xdg-open, so no screenshot is
# taken and flameshot's configuration is never read or changed.
#
# - the folder: the default (Screenshots in the pictures folder), a setting
#   with "~", a hostile name kept as data;
# - take: flameshot gets the mode, the folder as one argument and the
#   clipboard option; the folder is created; unknown modes refused;
# - open: xdg-open gets the folder, created first;
# - without flameshot the service is unavailable.
#
# Single-quoted $(...) below is meant literally: it is a hostile folder name.
# shellcheck disable=SC2016

set -euo pipefail

TEST_NAME="screenshot-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

bin="$tmp/bin" calls="$tmp/flameshot-calls" opened="$tmp/opened"
home="$tmp/home"
mkdir -p "$bin" "$home"
printf '#!/bin/sh\nprintf "%%s\\n" "$@" -- >>"%s"\n' "$calls" >"$bin/flameshot"
# The file search checks xdg-open with --version; only opened paths are recorded.
printf '#!/bin/sh\n[ "$1" = --version ] && exit 0\nprintf "%%s\\n" "$1" >>"%s"\n' "$opened" >"$bin/xdg-open"
printf '#!/bin/sh\necho "%s/Imágenes"\n' "$home" >"$bin/xdg-user-dir"
chmod +x "$bin/flameshot" "$bin/xdg-open" "$bin/xdg-user-dir"

mkdir -p "$(dirname "$cfg")"
echo '{ "version": 1 }' >"$cfg"
start_shell PATH="$bin:$PATH" HOME="$home"
st() { ipc screenshot status | jq -r "$1"; }
wait_for "ready" bash -c "[[ \$(qs ipc --pid $qs_pid call screenshot status 2>/dev/null | jq -r .status) == ready ]]"

section "folder"
expect "default: Screenshots in the pictures folder" "$(ipc screenshot folder)" "$home/Imágenes/Screenshots"
expect "copy by default" "$(st .copy)" "true"

section "take"
expect "region" "$(ipc screenshot take region)" "ok"
wait_for "flameshot ran" test -s "$calls"
expect "arguments: selection, folder, no delay, clipboard" "$(tr '\n' '|' <"$calls")" "gui|-p|$home/Imágenes/Screenshots|-d|0|-c|--|"
check "folder created" test -d "$home/Imágenes/Screenshots"
expect "unknown mode refused" "$(ipc screenshot take launch)" "screenshot.error.mode"
hostile="$tmp/\$(touch PWNED) shots"
expect "hostile folder set" "$(ipc config set screenshot.directory " \"$hostile\"")" "ok"
expect "copy off" "$(ipc config set screenshot.copy ' false')" "ok"
wait_for "folder follows the setting" bash -c "[[ \$(qs ipc --pid $qs_pid call screenshot folder) == '$hostile' ]]"
: >"$calls"
wait_for "idle" bash -c "[[ \$(qs ipc --pid $qs_pid call screenshot status | jq -r .busy) == false ]]"
expect "full" "$(ipc screenshot take full)" "ok"
wait_for "flameshot ran again" test -s "$calls"
expect "full screen, folder as one argument, no clipboard" "$(tr '\n' '|' <"$calls")" "full|-p|$hostile|-d|0|--|"
check "hostile folder created as data" test -d "$hostile"
check "nothing ran" test ! -e "$tmp/PWNED" -a ! -e PWNED -a ! -e "$home/PWNED"

section "open"
expect "open" "$(ipc screenshot open)" "ok"
wait_for "xdg-open got the folder" test -s "$opened"
expect "the folder" "$(cat "$opened")" "$hostile"
expect "home folder" "$(ipc config set screenshot.directory ' "~/Shots"')" "ok"
wait_for "tilde expanded" bash -c "[[ \$(qs ipc --pid $qs_pid call screenshot folder) == '$home/Shots' ]]"
expect "open creates it" "$(ipc screenshot open)" "ok"
wait_for "created" test -d "$home/Shots"

section "flameshot's configuration"
check "not created" test ! -e "$tmp/flameshot" -a ! -e "$home/.config/flameshot"

section "without flameshot"
stop_shell
bare="$tmp/bare"
mkdir -p "$bare"
for tool in qs sh; do ln -s "$(command -v "$tool")" "$bare/$tool"; done
start_shell PATH="$bare" HOME="$home"
wait_for "unavailable" bash -c "[[ \$(qs ipc --pid $qs_pid call screenshot status 2>/dev/null | jq -r .status) == unavailable ]]"
expect "take refused" "$(ipc screenshot take region)" "screenshot.error.unavailable"

finish
