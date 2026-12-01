#!/usr/bin/env bash
# Fake system services for integration tests (lib/fake_*.py), driven through
# a FIFO on their stdin. Source it after common.sh and dbus.sh; do not run it.
#
#   start_fake NAME SCRIPT BUS_NAME [ARGS...]
#                                     starts tests/integration/lib/SCRIPT ARGS and
#                                     waits until it owns BUS_NAME
#   fake NAME COMMAND                 sends a command and waits for "done"
#   stop_fake NAME                    asks it to quit (stop_fakes: all of them)
#
# Output goes to $tmp/NAME.out. Commands come from the test itself.
# tmp, repo_root, wait_for and fail come from common.sh.
# shellcheck disable=SC2154

declare -A fake_fd=() fake_pid=()

start_fake() {
    local name="$1" fd
    mkfifo "$tmp/$name.in"
    python3 "$repo_root/tests/integration/lib/$2" "${@:4}" <"$tmp/$name.in" >"$tmp/$name.out" 2>&1 &
    fake_pid[$name]=$!
    exec {fd}>"$tmp/$name.in"
    fake_fd[$name]=$fd
    wait_for "fake $name owns $3" grep -q "owned $3" "$tmp/$name.out"
}

fake() {
    local before
    before="$(grep -c '^done' "$tmp/$1.out" || true)"
    echo "$2" >&"${fake_fd[$1]}"
    for _ in $(seq 1 50); do
        [[ "$(grep -c '^done' "$tmp/$1.out" || true)" -gt "$before" ]] && return 0
        sleep 0.1
    done
    fail "fake $1 did not handle: $2"
}

# stop_fake NAME [COMMAND]: sends COMMAND (default "quit") and waits for the
# process to end. Later fakes inherit the FIFO's write end, so closing ours
# alone would not end its input.
stop_fake() {
    local pid="${fake_pid[$1]:-}" fd="${fake_fd[$1]:-}"
    [[ -n "$pid" ]] || return 0
    echo "${2:-quit}" >&"$fd" || true
    exec {fd}>&-
    for _ in $(seq 1 50); do kill -0 "$pid" 2>/dev/null || break; sleep 0.1; done
    kill -TERM "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
    unset "fake_fd[$1]" "fake_pid[$1]"
}

stop_fakes() {
    local name
    for name in "${!fake_pid[@]}"; do
        kill -TERM "${fake_pid[$name]}" 2>/dev/null || true
    done
}

# calls NAME PATTERN: how many lines of the fake's output match "call PATTERN".
calls() { grep -c "^call $2\$" "$tmp/$1.out" || true; }
