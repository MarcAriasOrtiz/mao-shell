#!/usr/bin/env bash
# Integration test for the window look from Settings (P5-030), headless, with
# a fake hyprctl that keeps gaps, border size, rounding and border colours
# like Hyprland with a Lua configuration (`eval`), so the user's Hyprland is
# never touched:
# - nothing applied while nothing is set;
# - a value is applied with `hyprctl eval`, Hyprland's own values kept once;
# - the borders follow the palette while paletteBorders is on;
# - a value out of range is refused by Settings;
# - nothing set puts Hyprland's own values back and forgets them.

set -euo pipefail

TEST_NAME="window-look"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

st() { ipc windowLook status | jq -c "$1"; }
st_is() { [[ "$(st "$1")" == "$2" ]]; }
state="$tmp/windows-state.json"
opt="$tmp/options"

# A palette whose color0 and color3 the borders take.
mkdir -p "${palette%/*}"
{
    printf '{"background":"#101010","foreground":"#eeeeee"'
    for i in $(seq 0 15); do
        case $i in 0) c="#464747" ;; 3) c="#88475a" ;; *) c="#$(printf '%02x' $((i * 10)))4040" ;; esac
        printf ',"color%d":"%s"' "$i" "$c"
    done
    printf '}\n'
} >"$palette"

# Hyprland's own: gaps 2 and 4 8 4 8, border 1, rounding 8, white and grey borders.
mkdir -p "$tmp/bin" "$opt"
printf '"css": "2 2 2 2"' >"$opt/general:gaps_in"
printf '"css": "4 8 4 8"' >"$opt/general:gaps_out"
printf '"int": 1' >"$opt/general:border_size"
printf '"int": 8' >"$opt/decoration:rounding"
printf '"gradient": "ffffffff 0deg"' >"$opt/general:col.active_border"
printf '"gradient": "ff444444 0deg"' >"$opt/general:col.inactive_border"
# getoption answers from the files; eval only logs what it is given (the
# checks read the log) and sets the plain numbers it can read back.
cat >"$tmp/bin/hyprctl" <<SH
#!/bin/sh
printf '%s\n' "\$*" >>"$tmp/hyprctl.log"
case "\$1" in
-j)
    [ "\$2" = getoption ] && [ -f "$opt/\$3" ] || exit 1
    printf '{"option": "%s", %s, "set": true }\n' "\$3" "\$(cat "$opt/\$3")" ;;
eval)
    for k in gaps_in border_size; do
        v=\$(printf '%s' "\$2" | sed -n "s/.* \$k = \([0-9]*\)[,} ].*/\1/p")
        [ -n "\$v" ] && printf '"int": %s' "\$v" >"$opt/general:\$k"
    done
    v=\$(printf '%s' "\$2" | sed -n 's/.* rounding = \([0-9]*\)[,} ].*/\1/p')
    [ -n "\$v" ] && printf '"int": %s' "\$v" >"$opt/decoration:rounding"
    echo ok ;;
*) exit 1 ;;
esac
SH
chmod +x "$tmp/bin/hyprctl"

start_shell PATH="$tmp/bin:$PATH" MAO_SHELL_WINDOWS_STATE="$state"
wait_for "window look service up" bash -c "[[ \$(qs ipc --pid $qs_pid call windowLook status 2>/dev/null | jq -r .status) == ready ]]"

section "nothing set"
expect "Hyprland's own shown" "$(st .own)" '{"gapsIn":"2","gapsOut":"4 8 4 8","borderSize":"1","rounding":"8"}'
check "no eval" bash -c "! grep -q '^eval hl.config' '$tmp/hyprctl.log'"
check "nothing kept" test ! -e "$state"

section "values"
expect "gaps in 6" "$(ipc config set windows.gapsIn ' 6')" "ok"
expect "rounding 0" "$(ipc config set windows.rounding ' 0')" "ok"
wait_for "applied" bash -c "grep -q 'gaps_in = 6.*rounding = 0' '$tmp/hyprctl.log'"
expect "with eval" "$(grep '^eval hl.config' "$tmp/hyprctl.log" | tail -n 1)" 'eval hl.config({ general = { gaps_in = 6, gaps_out = { top = 4, right = 8, bottom = 4, left = 8 }, border_size = 1, col = { active_border = { colors = { "0xffffffff" }, angle = 0 }, inactive_border = { colors = { "0xff444444" }, angle = 0 } } }, decoration = { rounding = 0 } })'
expect "Hyprland's own kept" "$(jq -s -c 'map(.option)' "$state")" '["general:gaps_in","general:gaps_out","general:border_size","decoration:rounding","general:col.active_border","general:col.inactive_border"]'
expect "kept privately" "$(stat -c %a "$state")" "600"
wait_for "own still Hyprland's" st_is .own.gapsIn '"2"'
expect "no error" "$(st .applyError)" '""'

section "borders from the palette"
expect "palette borders on" "$(ipc config set windows.paletteBorders ' true')" "ok"
wait_for "borders applied" bash -c "grep -q 'active_border = { colors = { \"0xff88475a\" }' '$tmp/hyprctl.log'"
check "inactive from color0" grep -q 'inactive_border = { colors = { "0xff464747" }' "$tmp/hyprctl.log"
expect "Hyprland's own kept only once" "$(jq -s -c '.[0].css' "$state")" '"2 2 2 2"'

section "checked"
expect "settings refuse 99 px gaps" "$(ipc settings set windows.gapsIn ' 99')" "settings.error.range"
expect "settings take Hyprland's own" "$(ipc settings set windows.borderSize ' -1')" "ok"

section "back to Hyprland's own"
for key in gapsIn rounding; do expect "$key Hyprland's own" "$(ipc config set windows.$key ' -1')" "ok"; done
expect "palette borders off" "$(ipc config set windows.paletteBorders ' false')" "ok"
wait_for "forgotten" test ! -e "$state"
expect "restored with eval" "$(grep '^eval hl.config' "$tmp/hyprctl.log" | tail -n 1)" 'eval hl.config({ general = { gaps_in = 2, gaps_out = { top = 4, right = 8, bottom = 4, left = 8 }, border_size = 1, col = { active_border = { colors = { "0xffffffff" }, angle = 0 }, inactive_border = { colors = { "0xff444444" }, angle = 0 } } }, decoration = { rounding = 8 } })'
wait_for "own shown" st_is .own.rounding '"8"'

finish
