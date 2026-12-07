#!/usr/bin/env bash
# Integration test for services/timer/TimerService.qml (P5-022), headless, with
# a fake notify-send and pw-play that only record their arguments: no real
# notification or sound.

set -euo pipefail

TEST_NAME="timer-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

st() { ipc timer status | jq -c "$1"; }
is() { [[ "$(st "$1")" == "$2" ]]; }
lines() { grep -c . "$tmp/$1.log" 2>/dev/null || true; }
lines_are() { [[ "$(lines "$1")" == "$2" ]]; }

mkdir -p "$tmp/bin"
for tool in notify-send pw-play; do
    cat >"$tmp/bin/$tool" <<SH
#!/bin/sh
printf '%s\n' "\$*" >>"$tmp/$tool.log"
SH
    chmod +x "$tmp/bin/$tool"
done

start_shell PATH="$tmp/bin:$PATH" MAO_SHELL_TIMER_SOUND="$tmp/alarm.oga" MAO_SHELL_DEV_MODULE=tests/modules/TimerProbe.qml
wait_for "service up" is .timer '"idle"'

section "timer"
expect "default duration" "$(st '[.duration, .left]')" "[300,300]"
expect "set" "$(ipc timer set 2)" "ok"
expect "set shown" "$(st '[.timer, .duration, .left]')" '["idle",2,2]'
expect "start" "$(ipc timer start)" "ok"
expect "running" "$(st .timer)" '"running"'
expect "pause" "$(ipc timer pause)" "ok"
paused_left="$(st .left)"
sleep 1.2
expect "paused: time kept" "$(st '[.timer, .left]')" "[\"paused\",$paused_left]"
expect "resume" "$(ipc timer resume)" "ok"
wait_for "finished" is .timer '"finished"'
expect "nothing left" "$(st .left)" "0"
wait_for "one notification" lines_are notify-send 1
check "notification text" grep -q -- "--app-name=mao-shell" "$tmp/notify-send.log"
wait_for "one sound" lines_are pw-play 1
check "sound file" grep -q -- "$tmp/alarm.oga" "$tmp/pw-play.log"
expect "reset" "$(ipc timer reset)" "ok"
expect "back to its duration" "$(st '[.timer, .left]')" '["idle",2]'

section "no sound when turned off"
expect "sound off" "$(ipc config set timer.sound false)" "ok"
wait_for "setting read" is .sound "false"
ipc timer set 1 >/dev/null
expect "start" "$(ipc timer start)" "ok"
wait_for "finished" is .timer '"finished"'
wait_for "second notification" lines_are notify-send 2
sleep 0.5
expect "still one sound" "$(lines pw-play)" "1"
expect "sound on" "$(ipc config set timer.sound true)" "ok"

section "set while running starts over"
ipc timer set 60 >/dev/null
ipc timer start >/dev/null
expect "set again" "$(ipc timer set 30)" "ok"
expect "idle at the new duration" "$(st '[.timer, .left]')" '["idle",30]'
expect "zero refused" "$(ipc timer set 0; ipc timer start)" "$(printf 'ok\nno duration')"

section "default time and click"
expect "default minutes" "$(ipc config set timer.defaultMinutes 2)" "ok"
wait_for "a stopped timer follows it" is '[.timer, .duration]' '["idle",120]'
expect "click starts" "$(ipc timer toggle)" "running"
expect "click pauses" "$(ipc timer toggle)" "paused"
expect "click resumes" "$(ipc timer toggle)" "running"
expect "default kept while running" "$(ipc config set timer.defaultMinutes 3; st .duration)" "$(printf 'ok\n120')"
ipc timer reset >/dev/null

section "stopwatch"
expect "start" "$(ipc timer stopwatch start)" "ok"
sleep 1.1
check "counts" bash -c "(( \$(qs ipc --pid $qs_pid call timer status | jq .elapsedMs) >= 1000 ))"
expect "pause" "$(ipc timer stopwatch pause)" "ok"
kept="$(st .elapsedMs)"
sleep 0.5
expect "paused: kept" "$(st '[.stopwatch, .elapsedMs]')" "[\"paused\",$kept]"
expect "reset" "$(ipc timer stopwatch reset)" "ok"
expect "back to zero" "$(st '[.stopwatch, .elapsedMs]')" '["idle",0]'
expect "unknown action" "$(ipc timer stopwatch jump)" "unknown action"

finish
