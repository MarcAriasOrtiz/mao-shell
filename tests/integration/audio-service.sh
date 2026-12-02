#!/usr/bin/env bash
# Integration test for services/audio/AudioService.qml (P3-005), against a
# private PipeWire + WirePlumber with test devices (lib/pipewire.sh): the
# user's audio is never touched.
#
# - without PipeWire the status becomes "unavailable";
# - changes made with wpctl reach the service, and requests sent through IPC
#   reach PipeWire (checked with wpctl);
# - the default device follows changes from both sides;
# - invalid requests are refused;
# - the service reconnects after PipeWire restarts.

set -euo pipefail

TEST_NAME="audio-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
# shellcheck source=tests/integration/lib/pipewire.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/pipewire.sh"

snap() { ipc audio snapshot | jq -r "$1"; }
is() { [[ "$(snap "$1")" == "$2" ]]; }
volume_is() { [[ "$(wp_volume "$1")" == "$2" ]]; }

# wait_long NAME SECONDS COMMAND...: like wait_for, with a longer limit.
wait_long() {
    local name="$1" seconds="$2"; shift 2
    for _ in $(seq 1 $((seconds * 10))); do
        if "$@" >/dev/null 2>&1; then pass "$name"; return 0; fi
        sleep 0.1
    done
    fail "$name (timed out)"
}

for tool in pipewire wireplumber wpctl pw-dump jq; do
    if ! command -v "$tool" >/dev/null; then
        echo "$TEST_NAME: $tool is not installed" >&2
        exit 1
    fi
done

# The user's own WirePlumber state (defaults, device volumes) must not change.
# stream-properties is left out: the user's WirePlumber rewrites it whenever any
# of their applications opens a stream, and this test opens no streams. The test
# devices must not appear in any file.
user_wp_state="${XDG_STATE_HOME:-$HOME/.local/state}/wireplumber"
user_wp_files() { (cd "$user_wp_state" 2>/dev/null && find . -type f ! -name stream-properties -printf '%f %s %t\n' | sort) || true; }
user_wp_before="$(user_wp_files)"

section "without PipeWire"
start_shell
wait_for "service answers" is .status initializing
wait_long "unavailable after the grace period" 8 is .status unavailable
expect "no sink" "$(snap .sink)" "null"
expect "no devices" "$(snap '.sinks | length')" "0"
expect "volume request refused" "$(ipc audio setVolume sink 50%)" "error: request refused"
expect "logged once" "$(grep -c 'PipeWire is not available' "$log")" "1"
stop_shell
mv "$log" "$log.without"

section "private PipeWire"
start_pipewire
start_shell "${pw_shell_env[@]}"
wait_for "ready" is .status ready
wait_for "default sink" is .sink.name mao_test_sink_a
expect "sink description" "$(snap .sink.description)" "Test Speakers"
wait_for "sink volume known" is .sink.volume 1
expect "sink not muted" "$(snap .sink.muted)" "false"
wait_for "default source" is .source.name mao_test_source_a
expect "two sinks" "$(snap '[.sinks[].name] | sort | join(",")')" "mao_test_sink_a,mao_test_sink_b"
expect "two sources" "$(snap '[.sources[].name] | sort | join(",")')" "mao_test_source_a,mao_test_source_b"
expect "default flagged" "$(snap '[.sinks[] | select(.isDefault) | .name] | join(",")')" "mao_test_sink_a"

section "wpctl -> service"
pw wpctl set-volume "$(pw_id mao_test_sink_a)" 0.4
wait_for "volume 0.4 seen" is .sink.volume 0.4
pw wpctl set-mute "$(pw_id mao_test_sink_a)" 1
wait_for "mute seen" is .sink.muted true
pw wpctl set-mute "$(pw_id mao_test_sink_a)" 0
wait_for "unmute seen" is .sink.muted false
pw wpctl set-volume "$(pw_id mao_test_source_a)" 0.7
wait_for "source volume 0.7 seen" is .source.volume 0.7

section "service -> wpctl"
expect "set 25%" "$(ipc audio setVolume sink 25%)" "ok"
wait_for "wpctl reports 0.25" volume_is mao_test_sink_a "0.25"
wait_for "service reports 0.25" is .sink.volume 0.25
expect "raise 10%" "$(ipc audio setVolume sink +10%)" "ok"
wait_for "wpctl reports 0.35" volume_is mao_test_sink_a "0.35"
expect "set 150%" "$(ipc audio setVolume sink 150%)" "ok"
wait_for "capped at 1.00" volume_is mao_test_sink_a "1.00"
expect "toggle mute" "$(ipc audio toggleMute sink)" "ok"
wait_for "wpctl reports muted" volume_is mao_test_sink_a "1.00 [MUTED]"
wait_for "service reports muted" is .sink.muted true
expect "toggle mute again" "$(ipc audio toggleMute sink)" "ok"
wait_for "wpctl reports unmuted" volume_is mao_test_sink_a "1.00"
expect "mute source" "$(ipc audio setMuted source true)" "ok"
wait_for "wpctl reports source muted" volume_is mao_test_source_a "0.70 [MUTED]"
expect "lower source" "$(ipc audio setVolume source 0.5)" "ok"
wait_for "wpctl reports source 0.50" volume_is mao_test_source_a "0.50 [MUTED]"

section "invalid requests"
expect "unknown kind" "$(ipc audio setVolume speakers 0.5)" "error: request refused"
expect "invalid volume" "$(ipc audio setVolume sink loud)" 'error: invalid volume "loud"'
expect "invalid mute value" "$(ipc audio setMuted sink maybe)" 'error: expected true or false, got "maybe"'
expect "unknown device" "$(ipc audio setDefault sink nope)" "error: request refused"
expect "source as sink refused" "$(ipc audio setDefault sink mao_test_source_b)" "error: request refused"
check "default sink unchanged" pw_default_is default.audio.sink mao_test_sink_a
expect "volume unchanged" "$(wp_volume mao_test_sink_a)" "1.00"

section "default device"
pw wpctl set-default "$(pw_id mao_test_sink_b)"
wait_for "wpctl default seen" is .sink.name mao_test_sink_b
expect "new default flagged" "$(snap '[.sinks[] | select(.isDefault) | .name] | join(",")')" "mao_test_sink_b"
wait_for "new sink volume known" is .sink.volume 1
expect "back to speakers" "$(ipc audio setDefault sink mao_test_sink_a)" "ok"
wait_for "PipeWire default is speakers" pw_default_is default.audio.sink mao_test_sink_a
wait_for "service follows" is .sink.name mao_test_sink_a
expect "webcam microphone" "$(ipc audio setDefault source mao_test_source_b)" "ok"
wait_for "PipeWire default source" pw_default_is default.audio.source mao_test_source_b
wait_for "service source follows" is .source.name mao_test_source_b
wait_for "volume of the new source known" is .source.volume 1

section "PipeWire restart"
stop_pipewire
wait_for "unavailable when PipeWire stops" is .status unavailable
expect "no sink while down" "$(snap .sink)" "null"
expect "loss logged" "$(grep -c 'connection to PipeWire lost' "$log")" "1"
start_pipewire
wait_long "ready again" 8 is .status ready
wait_for "default sink again" is .sink.name mao_test_sink_a
stop_shell

# The private WirePlumber kept its state in the test directory only.
check "WirePlumber state stayed private" test -d "$pw_dir/state/wireplumber"
expect "user's WirePlumber state untouched" "$(user_wp_files)" "$user_wp_before"
expect "no test device in the user's WirePlumber state" "$(grep -rl mao_test_ "$user_wp_state" 2>/dev/null || true)" ""

finish
