#!/usr/bin/env bash
# Integration test for the chosen keyboard layouts (P5-029), headless, with
# a fake hyprctl that keeps kb_layout and kb_variant like Hyprland with a Lua
# configuration (`eval`), so the user's Hyprland is never touched:
# - nothing applied while keyboard.layouts is empty;
# - a choice is applied with `hyprctl eval`, Hyprland's own values kept once;
# - the active layout is kept when it is still chosen;
# - unknown layouts are left out; a refused list is not saved;
# - an empty list puts Hyprland's own values back.

set -euo pipefail

TEST_NAME="keyboard-layouts"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

[[ -r /usr/share/X11/xkb/rules/evdev.lst ]] || { echo "keyboard-layouts: no xkb layout list, skipped"; exit 0; }

kb() { ipc keyboard status | jq -c "$1"; }
kb_is() { [[ "$(kb "$1")" == "$2" ]]; }
state="$tmp/keyboard-state.json"

mkdir -p "$tmp/bin"
printf 'es\n' >"$tmp/layout"; : >"$tmp/variant"; echo 0 >"$tmp/index"
# Devices from the current values; `eval` reads kb_layout and kb_variant from
# the Lua it is given and puts the first layout active, as Hyprland does.
cat >"$tmp/bin/hyprctl" <<SH
#!/bin/sh
printf '%s\n' "\$*" >>"$tmp/hyprctl.log"
case "\$1" in
-j)
    case "\$2 \$3" in
    "devices ") printf '{"mice":[],"keyboards":[{"name":"kb","layout":"%s","variant":"%s","active_layout_index":%s,"active_keymap":"x","main":true}]}\n' \
        "\$(cat "$tmp/layout")" "\$(cat "$tmp/variant")" "\$(cat "$tmp/index")" ;;
    "getoption input:kb_layout") printf '{"option": "input:kb_layout", "str": "%s", "set": true }\n' "\$(cat "$tmp/layout")" ;;
    "getoption input:kb_variant") printf '{"option": "input:kb_variant", "str": "%s", "set": true }\n' "\$(cat "$tmp/variant")" ;;
    *) exit 1 ;;
    esac ;;
eval)
    # Other services (window rules) eval too: only kb_layout is the keyboard's.
    case "\$2" in *kb_layout*) ;; *) echo ok; exit 0 ;; esac
    printf '%s' "\$2" | sed -n 's/.*kb_layout = "\([^"]*\)".*/\1/p' >"$tmp/layout"
    printf '%s' "\$2" | sed -n 's/.*kb_variant = "\([^"]*\)".*/\1/p' >"$tmp/variant"
    echo 0 >"$tmp/index"
    echo ok ;;
switchxkblayout) echo "\$3" >"$tmp/index"; echo ok ;;
*) exit 1 ;;
esac
SH
chmod +x "$tmp/bin/hyprctl"

start_shell PATH="$tmp/bin:$PATH" MAO_SHELL_KEYBOARD_STATE="$state"
wait_for "keyboard service up" bash -c "[[ \$(qs ipc --pid $qs_pid call keyboard status 2>/dev/null | jq -c '[.status, .catalog > 50]') == '[\"ready\",true]' ]]"

section "nothing chosen"
expect "Hyprland's own" "$(kb .layouts)" '["ES"]'
check "no eval" bash -c "! grep -q '^eval hl.config' '$tmp/hyprctl.log'"
check "nothing kept" test ! -e "$state"

section "a choice"
expect "choose es, us intl, fr" "$(ipc config set keyboard.layouts ' [{"layout":"es","variant":""},{"layout":"us","variant":"intl"},{"layout":"fr","variant":""}]')" "ok"
wait_for "applied" kb_is .layouts '["ES","US","FR"]'
expect "with eval" "$(grep '^eval hl.config' "$tmp/hyprctl.log" | tail -n 1)" 'eval hl.config({ input = { kb_layout = "es,us,fr", kb_variant = ",intl," } })'
expect "Hyprland's own kept" "$(jq -s -c 'map(.str)' "$state")" '["es",""]'
expect "kept privately" "$(stat -c %a "$state")" "600"
expect "names from xkb" "$(kb .applyError)" '""'

section "select"
expect "select fr" "$(ipc keyboard select 2)" "ok"
wait_for "fr active" kb_is .index 2
expect "switched to index 2" "$(grep '^switchxkblayout' "$tmp/hyprctl.log" | tail -n 1)" "switchxkblayout all 2"
expect "no such layout" "$(ipc keyboard select 7)" "no such layout"
expect "select es" "$(ipc keyboard select 0)" "ok"
wait_for "es active" kb_is .index 0

section "the active layout stays"
echo 2 >"$tmp/index"; ipc keyboard refresh >/dev/null
wait_for "French active" kb_is .index 2
expect "reorder: fr first" "$(ipc config set keyboard.layouts ' [{"layout":"fr","variant":""},{"layout":"es","variant":""}]')" "ok"
wait_for "reordered" kb_is .layouts '["FR","ES"]'
wait_for "French still active" kb_is .index 0
expect "drop fr" "$(ipc config set keyboard.layouts ' [{"layout":"es","variant":""},{"layout":"gb","variant":"extd"}]')" "ok"
wait_for "es and gb extd" kb_is .layouts '["ES","GB"]'
expect "variant" "$(cat "$tmp/variant")" ",extd"
expect "Hyprland's own kept only once" "$(jq -s -c 'map(.str)' "$state")" '["es",""]'

section "checked"
expect "five stored by hand" "$(ipc config set keyboard.layouts ' [{"layout":"es","variant":""},{"layout":"us","variant":""},{"layout":"fr","variant":""},{"layout":"de","variant":""},{"layout":"it","variant":""}]')" "ok"
wait_for "only the first four applied" kb_is .layouts '["ES","US","FR","DE"]'
expect "settings refuse five" "$(ipc settings set keyboard.layouts ' [{"layout":"es","variant":""},{"layout":"us","variant":""},{"layout":"fr","variant":""},{"layout":"de","variant":""},{"layout":"it","variant":""}]')" "settings.error.tooMany"
expect "settings refuse a bad code" "$(ipc settings set keyboard.layouts ' [{"layout":"es\"; os.exit()","variant":""}]')" "settings.error.keyboardLayout"
expect "unknown left out" "$(ipc config set keyboard.layouts ' [{"layout":"zz","variant":""},{"layout":"de","variant":""}]')" "ok"
wait_for "only de" kb_is .layouts '["DE"]'
check "no zz sent" bash -c "! grep -q 'kb_layout.*zz' '$tmp/hyprctl.log'"

section "back to Hyprland's own"
expect "empty" "$(ipc config set keyboard.layouts ' []')" "ok"
wait_for "es again" kb_is .layouts '["ES"]'
expect "variant empty" "$(cat "$tmp/variant")" ""
wait_for "forgotten" test ! -e "$state"

finish
