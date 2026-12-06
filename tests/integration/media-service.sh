#!/usr/bin/env bash
# Integration test for services/media/MediaService.qml (P3-006), on a private
# session bus (lib/dbus.sh) with fake MPRIS players (lib/mpris_player.py):
# the user's players (Spotify and others) are never seen or controlled.
#
# - players are listed with track, art, state and capabilities;
# - the active player follows the documented rule;
# - control requests reach the player and honour its capabilities;
# - playerctld's proxy is left out; players that quit disappear.

set -euo pipefail

TEST_NAME="media-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
# shellcheck source=tests/integration/lib/dbus.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/dbus.sh"

declare -A player_fd=() player_pid=()

# start_player NAME: starts a fake player owning org.mpris.MediaPlayer2.NAME.
# Its commands come from a FIFO; its output goes to $tmp/NAME.out.
start_player() {
    local name="$1" fd
    mkfifo "$tmp/$1.in"
    python3 "$repo_root/tests/integration/lib/mpris_player.py" "$name" <"$tmp/$name.in" >"$tmp/$name.out" 2>&1 &
    player_pid[$name]=$!
    exec {fd}>"$tmp/$name.in"
    player_fd[$name]=$fd
    wait_for "player $name on the bus" grep -q "owned org.mpris.MediaPlayer2.$name" "$tmp/$name.out"
}

# tell NAME COMMAND: sends a command to a fake player and waits for it.
tell() {
    local before
    before="$(grep -c '^done' "$tmp/$1.out" || true)"
    echo "$2" >&"${player_fd[$1]}"
    for _ in $(seq 1 50); do
        [[ "$(grep -c '^done' "$tmp/$1.out" || true)" -gt "$before" ]] && return 0
        sleep 0.1
    done
    fail "player $1 did not handle: $2"
}

# Asks the player to quit: later players inherit the FIFO's write end, so
# closing ours alone would not end its input.
stop_player() {
    local fd="${player_fd[$1]}" pid="${player_pid[$1]}"
    echo quit >&"$fd"
    exec {fd}>&-
    for _ in $(seq 1 50); do kill -0 "$pid" 2>/dev/null || break; sleep 0.1; done
    kill -TERM "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
    unset "player_fd[$1]" "player_pid[$1]"
}

stop_players() {
    local name
    for name in "${!player_pid[@]}"; do
        kill -TERM "${player_pid[$name]}" 2>/dev/null || true
    done
}

trap 'stop_players; stop_shell; stop_private_bus; cleanup' EXIT

calls() { grep -c "^call $2\$" "$tmp/$1.out" || true; }
snap() { ipc media snapshot | jq -r "$1"; }
is() { [[ "$(snap "$1")" == "$2" ]]; }
player() { printf '.players[] | select(.id == "org.mpris.MediaPlayer2.%s") | %s' "$1" "$2"; }

if ! python3 -c 'import gi; gi.require_version("Gio", "2.0")' 2>/dev/null; then
    echo "$TEST_NAME: python-gobject is not installed" >&2
    exit 1
fi

start_private_bus
start_shell
wait_for "service answers" is .status ready

section "no players"
expect "empty list" "$(snap '.players | length')" "0"
expect "no active player" "$(snap .activeId)" ""
expect "request refused" "$(ipc media play '')" "error: request refused"

section "players listed"
start_player alpha
wait_for "alpha listed" is "$(player alpha .identity)" "Test Player alpha"
expect "title" "$(snap "$(player alpha .title)")" "Track 1"
expect "artist" "$(snap "$(player alpha .artist)")" "Artist 1"
expect "album" "$(snap "$(player alpha .album)")" "Test Album"
expect "desktop entry" "$(snap "$(player alpha .desktopEntry)")" "mao-test-alpha"
expect "state" "$(snap "$(player alpha .state)")" "stopped"
expect "length" "$(snap "$(player alpha .lengthSeconds)")" "180"
expect "capabilities" "$(snap "$(player alpha '[.canControl, .canPlay, .canPause, .canGoNext, .canGoPrevious] | map(tostring) | join(",")')")" "true,true,true,true,true"
expect "alpha active" "$(snap .activeId)" "org.mpris.MediaPlayer2.alpha"
start_player beta
wait_for "beta listed" is '.players | length' 2
expect "newest player active when none plays" "$(snap .activeId)" "org.mpris.MediaPlayer2.beta"

section "active player rule"
tell alpha "state Playing"
wait_for "playing alpha active" is .activeId org.mpris.MediaPlayer2.alpha
tell beta "state Playing"
wait_for "most recent playing (beta) active" is .activeId org.mpris.MediaPlayer2.beta
tell beta "state Paused"
wait_for "only playing player (alpha) active" is .activeId org.mpris.MediaPlayer2.alpha
tell beta "track Other|Somebody|"
sleep 0.5
expect "track change on a paused player does not beat a playing one" "$(snap .activeId)" "org.mpris.MediaPlayer2.alpha"

section "control requests"
expect "pause active" "$(ipc media pause '')" "ok"
wait_for "alpha got Pause" test "$(calls alpha Pause)" = 1
wait_for "alpha paused" is "$(player alpha .state)" paused
expect "toggle alpha by id" "$(ipc media togglePlaying org.mpris.MediaPlayer2.alpha)" "ok"
# Quickshell sends Play (or Pause) when the state is known, PlayPause otherwise.
wait_for "alpha got Play" test "$(( $(calls alpha Play) + $(calls alpha PlayPause) ))" = 1
wait_for "alpha playing" is "$(player alpha .state)" playing
expect "next" "$(ipc media next '')" "ok"
wait_for "alpha on track 2" is "$(player alpha .title)" "Track 2"
expect "previous" "$(ipc media previous '')" "ok"
wait_for "alpha back on track 1" is "$(player alpha .title)" "Track 1"
expect "play beta by id" "$(ipc media play org.mpris.MediaPlayer2.beta)" "ok"
wait_for "beta got Play" test "$(calls beta Play)" = 1
wait_for "beta playing and active" is .activeId org.mpris.MediaPlayer2.beta
expect "beta untouched by alpha's requests" "$(calls beta Pause)$(calls beta Next)" "00"

section "capabilities honoured"
tell alpha "can CanGoNext false"
wait_for "canGoNext false seen" is "$(player alpha .canGoNext)" false
expect "next refused" "$(ipc media next org.mpris.MediaPlayer2.alpha)" "error: request refused"
expect "previous still allowed" "$(ipc media previous org.mpris.MediaPlayer2.alpha)" "ok"
tell alpha "can CanControl false"
wait_for "canControl false seen" is "$(player alpha .canControl)" false
expect "pause refused without control" "$(ipc media pause org.mpris.MediaPlayer2.alpha)" "error: request refused"
sleep 0.5
expect "no refused call reached alpha" "$(calls alpha Next)/$(calls alpha Pause)" "1/1"
expect "unknown player" "$(ipc media play org.mpris.MediaPlayer2.nope)" "error: request refused"

section "raise and selection"
expect "raise refused" "$(ipc media raise org.mpris.MediaPlayer2.beta)" "error: request refused"
tell beta "can CanRaise true"
wait_for "canRaise seen" is "$(player beta .canRaise)" true
expect "raise" "$(ipc media raise org.mpris.MediaPlayer2.beta)" "ok"
wait_for "beta got Raise" test "$(calls beta Raise)" = 1
expect "select alpha" "$(ipc media select org.mpris.MediaPlayer2.alpha)" "ok"
expect "alpha active although beta plays" "$(snap .activeId)" "org.mpris.MediaPlayer2.alpha"
tell beta "state Paused"
sleep 0.3
expect "selection kept" "$(snap .activeId)" "org.mpris.MediaPlayer2.alpha"
tell beta "state Playing"
wait_for "another player starting ends the selection" is .activeId org.mpris.MediaPlayer2.beta
expect "unknown player not selected" "$(ipc media select nope)" "error: request refused"

section "position"
at_least() { [[ "$(ipc media position "$1" | cut -d. -f1)" -ge "$2" ]]; }
tell beta "position 100"
wait_for "seek seen" at_least org.mpris.MediaPlayer2.beta 100
wait_for "advances while playing" at_least org.mpris.MediaPlayer2.beta 102
check "not past the real time" bash -c "[[ '$(ipc media position org.mpris.MediaPlayer2.beta | cut -d. -f1)' -lt 110 ]]"
expect "unknown player" "$(ipc media position nope)" "null"

section "seek"
expect "seek" "$(ipc media seek org.mpris.MediaPlayer2.beta 30)" "ok"
wait_for "player moved" bash -c "qs ipc --pid $qs_pid call media position org.mpris.MediaPlayer2.beta | grep -qE '^3[0-9]'"
check "request reached the player" grep -qE '^call (SetPosition|Seek)$' "$tmp/beta.out"
expect "invalid position" "$(ipc media seek org.mpris.MediaPlayer2.beta abc)" "error: request refused"
seeks="$(grep -cE '^call (SetPosition|Seek)$' "$tmp/beta.out")"
tell beta "can CanSeek false"
wait_for "canSeek false seen" is "$(player beta .canSeek)" false
expect "seek refused" "$(ipc media seek org.mpris.MediaPlayer2.beta 60)" "error: request refused"
sleep 0.3
expect "refused seek not sent" "$(grep -cE '^call (SetPosition|Seek)$' "$tmp/beta.out")" "$seeks"

section "art URL"
tell beta "track Song|Singer|file:///tmp/cover.png"
wait_for "file art kept" is "$(player beta .artUrl)" "file:///tmp/cover.png"
tell beta "track Song|Singer|https://example.org/cover.jpg"
wait_for "https art kept" is "$(player beta .artUrl)" "https://example.org/cover.jpg"
tell beta "track Song|Singer|javascript:alert(1)"
wait_for "other schemes dropped" is "$(player beta .artUrl)" ""

section "playerctld and removal"
start_player playerctld
sleep 0.5
expect "playerctld proxy not listed" "$(snap '[.players[].id] | sort | join(",")')" "org.mpris.MediaPlayer2.alpha,org.mpris.MediaPlayer2.beta"
stop_player beta
wait_for "beta gone" is '.players | length' 1
wait_for "active falls back to alpha" is .activeId org.mpris.MediaPlayer2.alpha
stop_player alpha
wait_for "no players left" is '.players | length' 0
expect "no active player" "$(snap .activeId)" ""

section "isolation"
check "fake players never on the user's bus" bash -c "! DBUS_SESSION_BUS_ADDRESS='$user_bus_address' busctl --user list --no-legend | grep -q 'MediaPlayer2\\.\\(alpha\\|beta\\)'"
check "fake player refuses to run without the private-bus marker" bash -c "! env -u MAO_SHELL_TEST_PRIVATE_BUS python3 '$repo_root/tests/integration/lib/mpris_player.py' gamma </dev/null"

stop_shell
finish
