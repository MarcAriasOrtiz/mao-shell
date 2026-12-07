#!/usr/bin/env bash
# Integration test for the quick utility services (P5-008), headless:
# KeyboardLayoutService with a fake hyprctl that serves a device list and
# records the switch; IdleInhibitService without Wayland (unavailable).

set -euo pipefail

TEST_NAME="utility-services"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

kb() { ipc keyboard status | jq -c "$1"; }
kb_is() { [[ "$(kb "$1")" == "$2" ]]; }

mkdir -p "$tmp/bin"
# The fake hyprctl answers `-j devices` from $tmp/devices.json and moves the
# active index on `switchxkblayout all next`.
cat >"$tmp/bin/hyprctl" <<SH
#!/bin/sh
printf '%s\n' "\$*" >>"$tmp/hyprctl.log"
case "\$*" in
    "-j devices") cat "$tmp/devices.json" ;;
    "switchxkblayout all next")
        i=\$(cat "$tmp/index"); n=\$(( (i + 1) % 2 )); echo \$n >"$tmp/index"
        sed -i "s/\"active_layout_index\": [0-9]*/\"active_layout_index\": \$n/" "$tmp/devices.json"
        echo ok ;;
    *) exit 1 ;;
esac
SH
chmod +x "$tmp/bin/hyprctl"
echo 0 >"$tmp/index"
cat >"$tmp/devices.json" <<'JSON'
{"mice": [], "keyboards": [
  {"name": "power-button", "layout": "es,us", "variant": "", "active_layout_index": 0, "active_keymap": "Spanish", "main": false},
  {"name": "kb", "layout": "es,us", "variant": "", "active_layout_index": 0, "active_keymap": "Spanish", "main": true}
]}
JSON

start_shell PATH="$tmp/bin:$PATH" MAO_SHELL_DEV_MODULE=tests/modules/UtilityProbe.qml
wait_for "keyboard service up" kb_is .status '"ready"'

section "keyboard layout"
expect "layouts" "$(kb '[.layouts, .index, .label]')" '[["ES","US"],0,"ES"]'
expect "switch" "$(ipc keyboard next)" "ok"
wait_for "next layout read" kb_is .label '"US"'
expect "switched every keyboard" "$(grep -c 'switchxkblayout all next' "$tmp/hyprctl.log")" "1"

section "one layout"
sed -i 's/"es,us"/"es"/g' "$tmp/devices.json"
expect "refresh" "$(ipc keyboard refresh)" "ok"
wait_for "one layout read" kb_is .layouts '["ES"]'
expect "nothing to switch" "$(ipc keyboard next)" "nothing to switch"
expect "no switch run" "$(grep -c 'switchxkblayout' "$tmp/hyprctl.log")" "1"

section "no usable answer"
echo 'garbage' >"$tmp/devices.json"
ipc keyboard refresh >/dev/null
wait_for "unavailable" kb_is .status '"unavailable"'

section "keep the screen on without Wayland"
expect "status" "$(ipc idleInhibit status | jq -c '[.status, .active]')" '["unavailable",false]'
expect "refused" "$(ipc idleInhibit set on)" "unavailable"
expect "still off" "$(ipc idleInhibit status | jq -c .active)" "false"
expect "bad argument" "$(ipc idleInhibit set maybe)" "expected on or off"

finish
