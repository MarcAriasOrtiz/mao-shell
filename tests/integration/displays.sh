#!/usr/bin/env bash
# Integration test for the displays service (P5-031), headless, with a fake
# hyprctl that keeps one monitor's state in a file, so the user's monitors are
# never touched:
# - nothing is applied without a kept setting;
# - modes the monitor does not offer never reach Hyprland;
# - a change not kept goes back by itself, also when the shell stops;
# - goBack ends the trial at once, and keep keeps it after the time;
# - kept settings are applied again at start; forget puts the old mode back;
# - a change Hyprland refuses ends the trial with the old values.

set -euo pipefail

TEST_NAME="displays"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

state="$tmp/run/monitors.json"
key="desc:Maker MODEL 123"
mkdir -p "$tmp/bin"
: >"$tmp/hyprctl.log"
echo "3440 1440 59.999 1 0 0 0" >"$tmp/monitor"

# Applies the last hl.monitor call it is given to the state file.
cat >"$tmp/bin/hyprctl" <<SH
#!/bin/bash
printf '%s\n' "\$*" >>"$tmp/hyprctl.log"
if [[ "\$*" == "-j monitors all" ]]; then
    read -r w h r s x y t <"$tmp/monitor"
    printf '[{"name":"HDMI-A-1","description":"Maker MODEL 123","width":%s,"height":%s,"refreshRate":%s,"scale":%s,"x":%s,"y":%s,"transform":%s,"focused":true,"disabled":false,"mirrorOf":"none","availableModes":["3440x1440@60.00Hz","1920x1080@60.00Hz","1920x1080@50.00Hz"]}]' "\$w" "\$h" "\$r" "\$s" "\$x" "\$y" "\$t"
    exit 0
fi
if [[ "\$1" == eval && "\$2" == *hl.monitor* ]]; then
    [[ -e "$tmp/refuse" && "\$2" == *1920x1080* ]] && { echo "error: refused"; exit 0; }
    re='mode = "([0-9]+)x([0-9]+)@([0-9.]+)", position = "(-?[0-9]+)x(-?[0-9]+)", scale = ([0-9.]+), transform = ([0-9])'
    [[ "\$2" =~ \$re ]] || { echo "error"; exit 0; }
    echo "\${BASH_REMATCH[1]} \${BASH_REMATCH[2]} \${BASH_REMATCH[3]} \${BASH_REMATCH[6]} \${BASH_REMATCH[4]} \${BASH_REMATCH[5]} \${BASH_REMATCH[7]}" >"$tmp/monitor"
    echo ok
    exit 0
fi
[[ "\$1" == eval ]] && { echo ok; exit 0; }
exit 1
SH
chmod +x "$tmp/bin/hyprctl"

st() { ipc displays status | jq -c "$1"; }
st_is() { [[ "$(st "$1")" == "$2" ]]; }
size() { cut -d' ' -f1,2 "$tmp/monitor"; }
size_is() { [[ "$(size)" == "$1" ]]; }
sent() { grep -c 'hl\.monitor' "$tmp/hyprctl.log" || true; }
no_token() { ! compgen -G "$state.trial-*" >/dev/null; }
start() {
    start_shell PATH="$tmp/bin:$PATH" MAO_SHELL_MONITORS_STATE="$state" MAO_SHELL_MONITOR_TRIAL_SECONDS="$1"
    wait_for "service up" bash -c "[[ \$(qs ipc --pid $qs_pid call displays status 2>/dev/null | jq -r .status) == ready ]]"
}

start 2

section "nothing kept"
expect "one monitor" "$(st .monitors)" "1"
expect "its mode" "$(ipc displays list | jq -r '.[0].mode')" "3440x1440@60.00"
wait_for "what it had is noted" test -s "$state"
expect "privately" "$(stat -c %a "$state")" "600"
expect "nothing applied" "$(sent)" "0"

section "the settings section"
expect "opens" "$(ipc settings open displays)" "ok"
sleep 0.5
check "without QML errors" bash -c "! grep -E 'Display(Editor|Prompt).*(Error|Unable|Cannot|undefined)' '$log'"

section "refused before Hyprland"
expect "a mode not offered" "$(ipc displays tryChange "$key" '{"mode":"99999x1@60"}')" "mode"
expect "a bad position" "$(ipc displays tryChange "$key" '{"x":"0\" })"}')" "value"
expect "another monitor" "$(ipc displays tryChange "DP-9" '{"scale":1}')" "unknown monitor"
expect "no change" "$(ipc displays tryChange "$key" '{"scale":1}')" "nothing to change"
expect "nothing sent" "$(sent)" "0"

section "not kept"
expect "on trial" "$(ipc displays tryChange "$key" '{"mode":"1920x1080@60.00"}')" "ok"
wait_for "applied" size_is "1920 1080"
wait_for "waiting" st_is .trial.phase '"waiting"'
expect "one at a time" "$(ipc displays tryChange "$key" '{"scale":2}')" "busy"
wait_for "back by itself" size_is "3440 1440"
wait_for "trial over" st_is .trial null
expect "too late to keep" "$(ipc displays keep)" "nothing to keep"
expect "nothing kept" "$(st .kept)" "[]"
check "no token left" no_token

section "refused by Hyprland"
touch "$tmp/refuse"
expect "on trial" "$(ipc displays tryChange "$key" '{"mode":"1920x1080@60.00"}')" "ok"
wait_for "trial over" st_is .trial null
expect "said so" "$(st .error)" '"not applied"'
expect "same mode" "$(size)" "3440 1440"
rm "$tmp/refuse"

section "the shell stops during the trial"
expect "on trial" "$(ipc displays tryChange "$key" '{"mode":"1920x1080@50.00"}')" "ok"
wait_for "applied" size_is "1920 1080"
kill -KILL "$qs_pid"
wait "$qs_pid" 2>/dev/null || true
qs_pid=""
expect "still the new mode" "$(size)" "1920 1080"
wait_for "back without the shell" size_is "3440 1440"

section "go back and keep"
start 3
expect "on trial" "$(ipc displays tryChange "$key" '{"mode":"1920x1080@60.00"}')" "ok"
wait_for "waiting" st_is .trial.phase '"waiting"'
expect "go back" "$(ipc displays goBack)" "ok"
wait_for "trial over" st_is .trial null
expect "back at once" "$(size)" "3440 1440"
expect "on trial" "$(ipc displays tryChange "$key" '{"mode":"1920x1080@60.00","scale":1.5}')" "ok"
wait_for "waiting" st_is .trial.phase '"waiting"'
expect "keep" "$(ipc displays keep)" "ok"
wait_for "kept" st_is '.kept[0].mode' '"1920x1080@60.00"'
check "no token left" no_token
sleep 3.5
expect "still there after the time" "$(size)" "1920 1080"
wait_for "in the configuration" bash -c "[[ \$(jq -r '.displays.monitors[0].scale' '$cfg') == 1.5 ]]"

section "restart"
stop_shell
echo "3440 1440 59.999 1 0 0 0" >"$tmp/monitor"
start 3
wait_for "applied at start" size_is "1920 1080"
before="$(sent)"
ipc displays refresh >/dev/null
sleep 0.7
expect "not applied again" "$(sent)" "$before"

check "still without QML errors" bash -c "! grep -E 'Display(Editor|Prompt).*(Error|Unable|Cannot|undefined)' '$log'"

section "forget"
wait_for "forget" bash -c "[[ \$(qs ipc --pid $qs_pid call displays forget '$key') == ok ]]"
wait_for "what it had before" size_is "3440 1440"
expect "nothing kept" "$(st .kept)" "[]"

finish
