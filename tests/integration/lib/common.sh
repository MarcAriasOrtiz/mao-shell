#!/usr/bin/env bash
# Shared helpers for tests/integration/*.sh. Source it; do not run it.
#
# Provides a headless shell instance (QT_QPA_PLATFORM=offscreen, no Wayland or
# Hyprland connection) with temporary XDG_CONFIG_HOME, XDG_CACHE_HOME and XDG_STATE_HOME,
# plus assertion helpers. The shell gets an empty PIPEWIRE_RUNTIME_DIR, so it
# never connects to the user's PipeWire (lib/pipewire.sh provides a private one),
# and an unreachable system bus, so it never talks to the user's NetworkManager
# or BlueZ (lib/dbus.sh provides a private one). Weather requests go to a closed
# local port, so nothing leaves the machine (lib/fake_weather_server.py provides
# a server).
# The caller sets TEST_NAME before sourcing.

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/mao-shell-test-${TEST_NAME:-integration}.XXXXXX")"
# Used by the tests that source this file.
# shellcheck disable=SC2034
cfg="$tmp/mao-shell/config.json"
# shellcheck disable=SC2034
palette="$tmp/cache/mao-shell/wallust.json"
log="$tmp/quickshell.log"
qs_pid=""
failures=0
test_system_bus=""

# The user's own mao-shell directories must not appear because of a test.
user_dirs=("${XDG_CONFIG_HOME:-$HOME/.config}/mao-shell" "${XDG_CACHE_HOME:-$HOME/.cache}/mao-shell" "${XDG_STATE_HOME:-$HOME/.local/state}/mao-shell")
user_dirs_before=""
for dir in "${user_dirs[@]}"; do [[ -e "$dir" ]] && user_dirs_before+="$dir "; done

cleanup() {
    if [[ -n "$qs_pid" ]] && kill -0 "$qs_pid" 2>/dev/null; then
        qs kill --pid "$qs_pid" >/dev/null 2>&1 || kill -TERM "$qs_pid" 2>/dev/null || true
        wait "$qs_pid" 2>/dev/null || true
    fi
    if [[ $failures -eq 0 ]]; then rm -rf "$tmp"; else echo "kept for inspection: $tmp" >&2; fi
}
trap cleanup EXIT

# Starts the shell from the repository with debug logging for mao.* categories.
# Optional arguments are extra NAME=value environment assignments.
# Arguments are optional, so calls without them are intended.
# shellcheck disable=SC2120
start_shell() {
    env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE -u PIPEWIRE_REMOTE \
        XDG_CONFIG_HOME="$tmp" XDG_CACHE_HOME="$tmp/cache" XDG_STATE_HOME="$tmp/state" QT_QPA_PLATFORM=offscreen \
        PIPEWIRE_RUNTIME_DIR="$tmp/no-pipewire" \
        DBUS_SYSTEM_BUS_ADDRESS="${test_system_bus:-unix:path=$tmp/no-system-bus}" \
        MAO_SHELL_ENGINE_HOME="$tmp/no-steam" MAO_CONFIG_DIR="$tmp/mao-term" MAO_SHELL_LOGIN_DIR="$tmp/login" MAO_SHELL_REFIND_DIR="$tmp/refind" MAO_SHELL_CLEANUP_ROOT="$tmp/cleanup" \
        MAO_SHELL_SECRET_TOOL="$tmp/no-secret-tool" MAO_SHELL_TEST_WEATHER_URL="http://127.0.0.1:1" "$@" \
        qs --no-color --log-rules "mao.*.debug=true" -p "$repo_root" >"$log" 2>&1 &
    qs_pid=$!
}

# Stops the shell started by start_shell and waits for it to exit.
stop_shell() {
    if [[ -n "$qs_pid" ]] && kill -0 "$qs_pid" 2>/dev/null; then
        qs kill --pid "$qs_pid" >/dev/null 2>&1 || kill -TERM "$qs_pid" 2>/dev/null || true
        wait "$qs_pid" 2>/dev/null || true
    fi
    qs_pid=""
}

pass() { printf '  ok   %s\n' "$1"; }
fail() { printf '  FAIL %s\n' "$1" >&2; failures=$((failures + 1)); }
section() { printf '%s: %s\n' "${TEST_NAME:-test}" "$1"; }

# ipc TARGET FUNCTION [ARGS...]
ipc() { qs ipc --pid "$qs_pid" call "$@"; }

# expect NAME ACTUAL EXPECTED
expect() {
    if [[ "$2" == "$3" ]]; then pass "$1"; else fail "$1: expected '$3', got '$2'"; fi
}

# check NAME COMMAND... : pass when COMMAND succeeds.
check() {
    local name="$1"; shift
    if "$@" >/dev/null 2>&1; then pass "$name"; else fail "$name"; fi
}

# wait_for NAME COMMAND... : retry for up to 5 s until COMMAND succeeds.
wait_for() {
    local name="$1"; shift
    for _ in $(seq 1 50); do
        if "$@" >/dev/null 2>&1; then pass "$name"; return 0; fi
        sleep 0.1
    done
    fail "$name (timed out)"
}

# Quickshell's own errors when no PipeWire daemon or NetworkManager answers:
# expected, because the shell is kept away from the user's PipeWire and
# system bus.
known_errors='quickshell\.service\.pipewire\.loop: Failed to connect pipewire context|quickshell\.network: Network will not work'

# finish: fails on errors in the Quickshell log or if the user's mao-shell
# directories were created, prints the summary and exits.
finish() {
    # Only the line's own level: a tool's message may say ERROR too.
    if grep -E '^ *([0-9-]+ [0-9:.]+ +)?(ERROR|CRIT|FATAL)( |:)' "$log" | grep -vE "$known_errors" >&2; then fail "errors in quickshell log"; fi
    local after=""
    for dir in "${user_dirs[@]}"; do [[ -e "$dir" ]] && after+="$dir "; done
    expect "user directories untouched" "$after" "$user_dirs_before"
    if [[ $failures -gt 0 ]]; then
        echo "${TEST_NAME:-test}: $failures failure(s); log: $log" >&2
        exit 1
    fi
    echo "${TEST_NAME:-test}: all checks passed"
}
