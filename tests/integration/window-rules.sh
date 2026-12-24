#!/usr/bin/env bash
# Integration test for the window rules (P5-016), headless, with a fake
# hyprctl that logs what it is given, so the user's Hyprland is never
# touched:
# - mao-shell's default rules applied at start;
# - rules are applied in one `hyprctl eval`, general ones first, and the
#   names in use kept in the state file (0600);
# - a change applies them under new names and turns the old ones off;
# - a restarted shell turns off what the last one applied (`config set` is
#   not saved, so it starts with no rules);
# - invalid rules are refused by Settings and left out by the service;
# - the user's rules are read in a sandbox (no file written, no command run,
#   nothing outside the configuration's directory) and imported;
# - a file chosen in the (fake) file dialog is read and imported, replacing
#   the rule of the same name;
# - no rules turns the last ones off.

set -euo pipefail

TEST_NAME="window-rules"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

st() { ipc windowRules status | jq -c "$1"; }
st_is() { [[ "$(st "$1")" == "$2" ]]; }
state="$tmp/window-rules-state.json"
evals() { grep -c '^eval' "$tmp/hyprctl.log" 2>/dev/null || true; }

mkdir -p "$tmp/bin"
: >"$tmp/hyprctl.log"
cat >"$tmp/bin/hyprctl" <<SH
#!/bin/sh
printf '%s\n' "\$*" >>"$tmp/hyprctl.log"
[ "\$1" = eval ] && { echo ok; exit 0; }
exit 1
SH
chmod +x "$tmp/bin/hyprctl"

# A Hyprland configuration of the user's, with a module that tries to get
# out of the sandbox: none of it may happen.
hypr="$tmp/hypr"
mkdir -p "$hypr/configs"
cat >"$hypr/hyprland.lua" <<'LUA'
hl.config({ general = { gaps_in = 2 } })
hl.bind("SUPER + Q", hl.dsp.window.close())
require("configs.rules")
require("configs.evil")
require("../outside")
LUA
cat >"$hypr/configs/rules.lua" <<'LUA'
local home = os.getenv("HOME")
hl.window_rule({ name = "general-opacity", match = { class = ".+" }, opacity = 0.9 })
hl.window_rule({ name = "kitty no blur", match = { class = "kitty" }, no_blur = true, opacity = "0.85 0.7" })
hl.window_rule({ name = "suppress", match = { class = ".*" }, suppress_event = "maximize" })
LUA
cat >"$hypr/configs/evil.lua" <<LUA
local f = io.open("$tmp/written-by-lua", "w")
if f then f:write("x") end
if os.execute then os.execute("touch $tmp/run-by-lua") end
if load then load("x = 1") end
LUA
printf 'hl.window_rule({ name = "outside", match = { class = "x" }, pin = true })\n' >"$tmp/outside.lua"

start_shell PATH="$tmp/bin:$PATH" MAO_SHELL_WINDOW_RULES_STATE="$state" MAO_SHELL_HYPR_RULES_CONFIG="$hypr/hyprland.lua"
wait_for "window rules service up" bash -c "[[ \$(qs ipc --pid $qs_pid call windowRules status 2>/dev/null | jq -r .status) == ready ]]"

section "the default rules"
# mao-shell's own rules by default (the user's, 2026-12-22): seven.
wait_for "defaults applied" st_is .applied 7
check "general first" bash -c "grep '^eval.*window_rule' '$tmp/hyprctl.log' | head -n 1 | grep -q 'mao-[a-z0-9]*-general-opacity\", match = { class = \".+\" }, opacity = \"0.9\"'"

section "rules"
rules=' [{"name":"kitty","enabled":true,"match":{"class":"kitty","title":""},"props":{"no_blur":true,"opacity":0.85}},{"name":"general","enabled":true,"match":{"class":".+","title":""},"props":{"opacity":0.9,"opacity_inactive":0.6}}]'
expect "two rules" "$(ipc config set windowRules.rules "$rules")" "ok"
wait_for "applied" st_is .applied 2
last="$(grep '^eval.*window_rule' "$tmp/hyprctl.log" | tail -n 1)"
check "general first" bash -c "[[ '$last' =~ mao-[a-z0-9]+-general.*mao-[a-z0-9]+-kitty ]]"
check "inactive opacity" grep -q 'opacity = "0.9 0.6"' "$tmp/hyprctl.log"
expect "names kept" "$(jq -c 'map(sub("mao-[a-z0-9]+-"; ""))' "$state")" '["general","kitty"]'
expect "kept privately" "$(stat -c %a "$state")" "600"
first_names="$(jq -r '.[]' "$state")"

section "a change"
expect "kitty only" "$(ipc config set windowRules.rules ' [{"name":"kitty","enabled":true,"match":{"class":"kitty","title":""},"props":{"rounding":0}}]')" "ok"
wait_for "one applied" st_is .applied 1
last="$(grep '^eval.*window_rule' "$tmp/hyprctl.log" | tail -n 1)"
for name in $first_names; do
    check "old $name turned off" bash -c "[[ '$last' == *'name = \"$name\", enabled = false'* ]]"
done
check "rounding" bash -c "[[ '$last' == *'rounding = 0'* ]]"

section "another setting"
sends="$(grep -c '^eval.*window_rule' "$tmp/hyprctl.log")"
expect "set" "$(ipc config set clipboard.maxItems 77)" "ok"
sleep 1
expect "the rules not sent again" "$(grep -c '^eval.*window_rule' "$tmp/hyprctl.log")" "$sends"

section "checked"
bad=' [{"name":"kitty","enabled":true,"match":{"class":"kitty","title":""},"props":{"rounding":0}},{"name":"x","enabled":true,"match":{"class":"foot","title":""},"props":{"workspace":"3\" }) os.exit() --"}}]'
expect "a bad rule stored by hand" "$(ipc config set windowRules.rules "$bad")" "ok"
wait_for "left out" grep -q "1 window rule(s) not valid, left out" "$log"
expect "the good one still applied" "$(st .applied)" "1"
check "nothing of it sent" bash -c "! grep -q 'os.exit' '$tmp/hyprctl.log'"

section "restart"
kept="$(jq -r '.[0]' "$state")"
stop_shell
start_shell PATH="$tmp/bin:$PATH" MAO_SHELL_WINDOW_RULES_STATE="$state" MAO_SHELL_HYPR_RULES_CONFIG="$hypr/hyprland.lua"
wait_for "up again" bash -c "[[ \$(qs ipc --pid $qs_pid call windowRules status 2>/dev/null | jq -r .status) == ready ]]"
last="$(grep '^eval.*window_rule' "$tmp/hyprctl.log" | tail -n 1)"
check "the last shell's rule turned off" bash -c "[[ '$last' == *'name = \"$kept\", enabled = false'* ]]"

section "the user's rules"
expect "read" "$(ipc windowRules readUser)" "ok"
wait_for "read done" bash -c "[[ \$(qs ipc --pid $qs_pid call windowRules userRules | jq -r .status) == ready ]]"
user() { ipc windowRules userRules | jq -c "$1"; }
expect "three rules" "$(user '[.rules[].rule.name]')" '["general-opacity","kitty-no-blur","suppress"]'
expect "importable" "$(user '[.rules[].importable]')" '[true,true,false]'
expect "both opacities" "$(ipc windowRules userRules | jq -S -c '.rules[1].rule.props')" '{"no_blur":true,"opacity":0.85,"opacity_inactive":0.7}'
expect "leaving the directory refused" "$(user '[.errors[] | test("not allowed")]')" '[true]'
check "no file written" test ! -e "$tmp/written-by-lua"
check "no command run" test ! -e "$tmp/run-by-lua"
check "nothing outside read" bash -c "[[ \$(qs ipc --pid $qs_pid call windowRules userRules | jq '[.rules[].rule.name] | index(\"outside\")') == null ]]"
expect "start from one rule" "$(ipc config set windowRules.rules ' [{"name":"kitty","enabled":true,"match":{"class":"kitty","title":""},"props":{"rounding":0}}]')" "ok"
wait_for "one rule" st_is .applied 1
expect "import two" "$(ipc windowRules importRules ' ["general-opacity","kitty-no-blur","suppress"]')" "ok"
wait_for "imported and applied" st_is .applied 3
expect "the same name replaced" "$(ipc config get windowRules.rules | jq -S -c '[.[] | select(.name == "kitty-no-blur") | .props]')" '[{"no_blur":true,"opacity":0.85,"opacity_inactive":0.7}]'
expect "import it again" "$(ipc windowRules importRules ' ["kitty-no-blur"]')" "ok"
expect "still once" "$(ipc config get windowRules.rules | jq -c '[.[].name]')" '["kitty","general-opacity","kitty-no-blur"]' 
expect "nothing importable" "$(ipc windowRules importRules ' ["suppress"]')" "nothing to import"

section "a file chosen in the dialog"
other="$tmp/other.lua"
printf 'hl.window_rule({ name = "kitty-no-blur", match = { class = "kitty" }, rounding = 3 })\n' >"$other"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >"%s/zenity.args"\necho "%s"\n' "$tmp" "$other" >"$tmp/bin/zenity"
chmod +x "$tmp/bin/zenity"
expect "dialog opened" "$(ipc windowRules chooseFile)" "ok"
wait_for "that file read" bash -c "[[ \$(qs ipc --pid $qs_pid call windowRules importFile) == '$other' ]]"
wait_for "its rule listed" bash -c "[[ \$(qs ipc --pid $qs_pid call windowRules userRules | jq -c '[.rules[].rule.props.rounding]') == '[3]' ]]"
check "only Lua files offered" grep -q -- "--file-filter=Lua | \*.lua" "$tmp/zenity.args"
expect "import it" "$(ipc windowRules importRules ' ["kitty-no-blur"]')" "ok"
expect "replaced with the file's" "$(ipc config get windowRules.rules | jq -c '[.[] | select(.name == "kitty-no-blur") | .props]')" '[{"rounding":3}]'

section "no rules"
expect "empty" "$(ipc config set windowRules.rules ' []')" "ok"
wait_for "none applied" st_is .applied 0
expect "state empty" "$(cat "$state")" "[]"

finish
