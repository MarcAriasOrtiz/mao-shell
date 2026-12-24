#!/usr/bin/env bash
# Integration test for services/applications/TerminalThemeService.qml with a
# fake Mao-Term and its own folder: the user's terminal is never touched.

set -euo pipefail

TEST_NAME="terminal-theme"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

home="$tmp/home"
look="$tmp/mao-term/desktop.toml"
program="$home/.local/bin/mao-term"
mkdir -p "$home/.local/bin" "$tmp/mao-term"
echo 'theme = "Mine"' >"$tmp/mao-term/config.toml"

status_is() { [[ "$(ipc terminal status)" == "$1" ]]; }
terminal_is() { [[ "$(ipc applications status | jq -r .terminal)" == "$1" ]]; }
has() { grep -qF -- "$1" "$look" 2>/dev/null; }
no_look() { [[ ! -e "$look" ]]; }
set_value() { expect "set $1" "$(ipc config set "$1" "$2")" "ok"; }

# A Mao-Term from before the desktop's look: not used.
printf '#!/bin/sh\n' >"$program"
chmod +x "$program"
start_shell HOME="$home" TERMINAL= PATH="/usr/bin:/bin"

section "without a Mao-Term that reads it"
wait_for "reported" status_is missing
check "nothing written" no_look
check "not chosen as the terminal" bash -c "! qs ipc --pid $qs_pid call applications status | grep -q mao-term"

section "with one"
printf '#!/bin/sh\n# desktop.toml\n' >"$program"
expect "look again" "$(ipc terminal refresh)" "ok"
wait_for "written" status_is applied
check "the palette's background" has 'background = "#'
check "no font of its own" bash -c "! grep -q family '$look'"

section "follows the settings and the palette"
set_value terminal.fontSize 15
set_value terminal.opacity 80
set_value fonts.numbers '"Hack"'
wait_for "font" has 'family = "Hack"'
wait_for "size" has 'size = 15'
wait_for "opacity" has 'opacity = 0.8'
mkdir -p "$(dirname "$palette")"
jq -n '{source: "wallust", background: "#102030", foreground: "#E9E3D9"} + ([range(16) | {"color\(.)": "#90836F"}] | add)' >"$palette.tmp"
mv "$palette.tmp" "$palette"
wait_for "new wallpaper" has 'background = "#102030"'

section "turned off and on"
set_value terminal.follow false
wait_for "removed" no_look
wait_for "off" status_is off
set_value terminal.follow true
wait_for "back" has 'background = "#102030"'

section "somebody else's file"
echo 'name = "other"' >"$look"
expect "again" "$(ipc terminal refresh)" "ok"
wait_for "left alone" status_is foreign
expect "unchanged" "$(cat "$look")" 'name = "other"'
expect "config.toml untouched" "$(cat "$tmp/mao-term/config.toml")" 'theme = "Mine"'

section "the reference terminal"
stop_shell
start_shell HOME="$home" TERMINAL= PATH="/usr/bin:/bin"
wait_for "found outside PATH" terminal_is "$program"

finish
