#!/usr/bin/env bash
# Integration test for the window rules (P5-016), headless, with a fake
# hyprctl that logs what it is given, so the user's Hyprland is never
# touched:
# - nothing applied while there are no rules;
# - rules are applied in one `hyprctl eval`, general ones first, and the
#   names in use kept in the state file (0600);
# - a change applies them under new names and turns the old ones off;
# - a restarted shell turns off what the last one applied (`config set` is
#   not saved, so it starts with no rules);
# - invalid rules are refused by Settings and left out by the service;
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

start_shell PATH="$tmp/bin:$PATH" MAO_SHELL_WINDOW_RULES_STATE="$state"
wait_for "window rules service up" bash -c "[[ \$(qs ipc --pid $qs_pid call windowRules status 2>/dev/null | jq -r .status) == ready ]]"

section "no rules"
expect "nothing applied" "$(st .applied)" "0"
check "no eval" bash -c "[[ \$(grep -c '^eval' '$tmp/hyprctl.log') == 0 ]]"

section "rules"
rules=' [{"name":"kitty","enabled":true,"match":{"class":"kitty","title":""},"props":{"no_blur":true,"opacity":0.85}},{"name":"general","enabled":true,"match":{"class":".+","title":""},"props":{"opacity":0.9,"opacity_inactive":0.6}}]'
expect "two rules" "$(ipc config set windowRules.rules "$rules")" "ok"
wait_for "applied" st_is .applied 2
last="$(grep '^eval' "$tmp/hyprctl.log" | tail -n 1)"
check "general first" bash -c "[[ '$last' =~ mao-[a-z0-9]+-general.*mao-[a-z0-9]+-kitty ]]"
check "inactive opacity" grep -q 'opacity = "0.9 0.6"' "$tmp/hyprctl.log"
expect "names kept" "$(jq -c 'map(sub("mao-[a-z0-9]+-"; ""))' "$state")" '["general","kitty"]'
expect "kept privately" "$(stat -c %a "$state")" "600"
first_names="$(jq -r '.[]' "$state")"

section "a change"
expect "kitty only" "$(ipc config set windowRules.rules ' [{"name":"kitty","enabled":true,"match":{"class":"kitty","title":""},"props":{"rounding":0}}]')" "ok"
wait_for "one applied" st_is .applied 1
last="$(grep '^eval' "$tmp/hyprctl.log" | tail -n 1)"
for name in $first_names; do
    check "old $name turned off" bash -c "[[ '$last' == *'name = \"$name\", enabled = false'* ]]"
done
check "rounding" bash -c "[[ '$last' == *'rounding = 0'* ]]"

section "checked"
bad=' [{"name":"kitty","enabled":true,"match":{"class":"kitty","title":""},"props":{"rounding":0}},{"name":"x","enabled":true,"match":{"class":"foot","title":""},"props":{"workspace":"3\" }) os.exit() --"}}]'
expect "a bad rule stored by hand" "$(ipc config set windowRules.rules "$bad")" "ok"
wait_for "left out" grep -q "1 window rule(s) not valid, left out" "$log"
expect "the good one still applied" "$(st .applied)" "1"
check "nothing of it sent" bash -c "! grep -q 'os.exit' '$tmp/hyprctl.log'"

section "restart"
kept="$(jq -r '.[0]' "$state")"
stop_shell
start_shell PATH="$tmp/bin:$PATH" MAO_SHELL_WINDOW_RULES_STATE="$state"
wait_for "up again" bash -c "[[ \$(qs ipc --pid $qs_pid call windowRules status 2>/dev/null | jq -r .status) == ready ]]"
last="$(grep '^eval' "$tmp/hyprctl.log" | tail -n 1)"
check "the last shell's rule turned off" bash -c "[[ '$last' == *'name = \"$kept\", enabled = false'* ]]"

section "no rules"
expect "empty" "$(ipc config set windowRules.rules ' []')" "ok"
wait_for "none applied" st_is .applied 0
expect "state empty" "$(cat "$state")" "[]"

finish
