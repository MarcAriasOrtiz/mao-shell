#!/usr/bin/env bash
# Integration test for Hyprland's settings (P5-031), headless, with a fake
# hyprctl that logs what it is given, so the user's Hyprland is never touched:
# - mao-shell's defaults applied at start, Hyprland's own values kept (0600);
# - options set elsewhere (gaps) or unsafe are left out;
# - an option taken out goes back to Hyprland's own, after a restart too;
# - what Hyprland refuses is reported.

set -euo pipefail

TEST_NAME="hyprland-options"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

state="$tmp/run/hyprland.json"
mkdir -p "$tmp/bin"
: >"$tmp/hyprctl.log"
cat >"$tmp/bin/hyprctl" <<SH
#!/bin/bash
case "\$1 \$2 \$3" in
    "-j getoption decoration:blur:size") echo '{"option": "decoration:blur:size", "int": 8, "set": false }'; exit 0 ;;
    "-j getoption decoration:inactive_opacity") echo '{"option": "decoration:inactive_opacity", "float": 1.000000, "set": false }'; exit 0 ;;
    "-j descriptions "*) echo '[{"name":"decoration:blur:size","description":"blur size","default":8,"min":0,"max":100}]'; exit 0 ;;
    "-j getoption "*) echo "no such option"; exit 0 ;;
    "-j animations "*) echo '[[{"name":"global","overridden":true,"bezier":"default","enabled":true,"speed":8,"style":""},{"name":"fade","overridden":false,"bezier":"","enabled":true,"speed":0,"style":""}],[]]'; exit 0 ;;
esac
if [[ "\$1" == eval && "\$2" == *hl.config* || "\$2" == *hl.animation* ]]; then
    printf '%s\n' "\$2" >>"$tmp/hyprctl.log"
    [[ "\$2" == *"size = 9999"* ]] && { echo "error: x:1: error setting 'decoration.blur.size': value 9999 is more than the maximum of 100"; exit 7; }
fi
[[ "\$1" == eval ]] && { echo ok; exit 0; }
exit 1
SH
chmod +x "$tmp/bin/hyprctl"

st() { ipc hyprlandOptions status | jq -c "$1"; }
st_is() { [[ "$(st "$1")" == "$2" ]]; }
# What was sent since the last fresh.
fresh() { : >"$tmp/hyprctl.log"; }
last_has() { grep -qF -- "$1" "$tmp/hyprctl.log"; }
start() {
    start_shell PATH="$tmp/bin:$PATH" MAO_SHELL_HYPRLAND_STATE="$state" MAO_SHELL_WINDOW_RULES_STATE="$tmp/rules.json"
    wait_for "service up" bash -c "[[ \$(qs ipc --pid $qs_pid call hyprlandOptions status 2>/dev/null | jq -r .status) == ready ]]"
}

start
section "the defaults"
check "blur" last_has "hl.config({ decoration = { blur = { size = 2 } } })"
check "opacity" last_has "hl.config({ decoration = { inactive_opacity = 0.5 } })"
check "a curve" last_has 'hl.curve("wind"'
check "an animation" last_has 'hl.animation({ leaf = "fade", enabled = true, speed = 10, bezier = "default" })'
expect "own value kept" "$(jq -c '.options["decoration:blur:size"].value' "$state")" "8"
expect "privately" "$(stat -c %a "$state")" "600"

section "a change"
fresh
expect "set" "$(ipc config set hyprland.options ' [{"name":"decoration:blur:size","value":5},{"name":"general:gaps_in","value":3},{"name":"debug:disable_logs","value":false}]')" "ok"
wait_for "applied" last_has "size = 5"
check "gaps belong to Windows" bash -c "! grep -q gaps_in '$tmp/hyprctl.log'"
check "debug never" bash -c "! grep -q disable_logs '$tmp/hyprctl.log'"
check "taken out, back to its own" last_has "inactive_opacity = 1"

section "the catalogue"
expect "asked" "$(ipc hyprlandOptions readCatalog)" "ok"
wait_for "found by its explanation" bash -c "[[ \$(qs ipc --pid $qs_pid call hyprlandOptions find 'size blur' | jq -c 'map([.name, .max])') == '[[\"decoration:blur:size\",100]]' ]]"

section "one at a time"
fresh
expect "set" "$(ipc hyprlandOptions set decoration:blur:size 7)" "ok"
wait_for "applied" last_has "size = 7"
expect "not one of Windows" "$(ipc hyprlandOptions set general:gaps_in 7)" "settings.error.type"
fresh
expect "reset" "$(ipc hyprlandOptions reset decoration:blur:size)" "ok"
wait_for "its own" last_has "size = 8"

section "refused"
expect "set" "$(ipc config set hyprland.options ' [{"name":"decoration:blur:size","value":9999}]')" "ok"
# (The fake only knows two animations: the other defaults are refused too.)
wait_for "reported" st_is '.refused | index("decoration.blur.size") != null' true

section "restart"
stop_shell
fresh
mkdir -p "$(dirname "$cfg")"
jq -n --argjson v "$(jq .version "$repo_root/config/defaults.json")" '{version: $v, hyprland: {options: [], animations: [], curves: []}}' >"$cfg"
start
check "blur back to its own" last_has "size = 8"
check "the animation too" last_has 'hl.animation({ leaf = "fade", enabled = true, speed = 8, bezier = "default" })'

finish
