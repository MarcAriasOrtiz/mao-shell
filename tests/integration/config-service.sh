#!/usr/bin/env bash
# Integration test for services/config/ConfigService.qml.
#
# Runs the real shell headless (QT_QPA_PLATFORM=offscreen, no Wayland or
# Hyprland connection) with a temporary XDG_CONFIG_HOME, and drives the service
# through its IPC handler. The user's real configuration is never touched.

set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/mao-shell-test-config.XXXXXX")"
cfg="$tmp/mao-shell/config.json"
log="$tmp/quickshell.log"
qs_pid=""
failures=0

cleanup() {
    if [[ -n "$qs_pid" ]] && kill -0 "$qs_pid" 2>/dev/null; then
        qs kill --pid "$qs_pid" >/dev/null 2>&1 || kill -TERM "$qs_pid" 2>/dev/null || true
        wait "$qs_pid" 2>/dev/null || true
    fi
    if [[ $failures -eq 0 ]]; then rm -rf "$tmp"; else echo "kept for inspection: $tmp" >&2; fi
}
trap cleanup EXIT

pass() { printf '  ok   %s\n' "$1"; }
fail() { printf '  FAIL %s\n' "$1" >&2; failures=$((failures + 1)); }

ipc() { qs ipc --pid "$qs_pid" call config "$@"; }

# expect NAME ACTUAL EXPECTED
expect() {
    if [[ "$2" == "$3" ]]; then pass "$1"; else fail "$1: expected '$3', got '$2'"; fi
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

# check NAME COMMAND... : pass when COMMAND succeeds.
check() {
    local name="$1"; shift
    if "$@" >/dev/null 2>&1; then pass "$name"; else fail "$name"; fi
}

set_refused() { [[ "$(ipc set accessibility.reducedMotion true)" == error:* ]]; }

status_is() { [[ "$(ipc status)" == "$1"* ]]; }
get_is() { [[ "$(ipc get "$1")" == "$2" ]]; }

mkdir -p "$tmp"
env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
    XDG_CONFIG_HOME="$tmp" QT_QPA_PLATFORM=offscreen \
    qs --no-color --log-rules "mao.*.debug=true" -p "$repo_root" >"$log" 2>&1 &
qs_pid=$!

echo "config-service: missing user file"
wait_for "service becomes ready" status_is "ready"
expect "default value" "$(ipc get accessibility.reducedMotion)" "false"
check "no file created without changes" test ! -e "$cfg"

echo "config-service: set"
expect "set valid value" "$(ipc set accessibility.reducedMotion true)" "ok"
expect "value applied" "$(ipc get accessibility.reducedMotion)" "true"
wait_for "file written" test -s "$cfg"
expect "file contains only the override" "$(jq -c . "$cfg")" '{"accessibility":{"reducedMotion":true},"version":1}'
expect "unknown setting rejected" "$(ipc set nope 1)" 'error: unknown setting "nope"'
expect "wrong type rejected" "$(ipc set accessibility.highContrast '"yes"')" 'error: "accessibility.highContrast" expects boolean, got string'
expect "group rejected" "$(ipc set accessibility '{}')" 'error: "accessibility" is a group, set its settings individually'

saves_before="$(grep -c 'mao.services.config: saved' "$log" || true)"
ipc set accessibility.highContrast true >/dev/null
ipc set accessibility.highContrast false >/dev/null
ipc set accessibility.highContrast true >/dev/null
sleep 1
saves_after="$(grep -c 'mao.services.config: saved' "$log" || true)"
expect "three quick sets write once" "$((saves_after - saves_before))" "1"
expect "last value wins" "$(jq -c .accessibility.highContrast "$cfg")" "true"

echo "config-service: external edits"
printf '{ "version": 1, "accessibility": { "highContrast": true }, "extra": 1 }\n' >"$cfg"
wait_for "external edit picked up" get_is accessibility.highContrast "true"
expect "removed override returns to default" "$(ipc get accessibility.reducedMotion)" "false"
expect "unknown key does not degrade" "$(ipc status)" "ready"
expect "set keeps unknown keys" "$(ipc set accessibility.reducedMotion true)" "ok"
wait_for "unknown key kept in file" bash -c "jq -e '.extra == 1 and .accessibility.reducedMotion == true' '$cfg'"

echo "config-service: invalid values"
printf '{ "version": 1, "accessibility": { "reducedMotion": "on", "highContrast": true } }\n' >"$cfg"
wait_for "wrong type degrades" status_is "degraded"
expect "wrong type falls back to default" "$(ipc get accessibility.reducedMotion)" "false"
expect "valid sibling kept" "$(ipc get accessibility.highContrast)" "true"

echo "config-service: corrupt file"
printf '{ "version": 1, ' >"$cfg"
wait_for "corrupt file degrades" status_is "degraded"
expect "defaults in use" "$(ipc get accessibility.highContrast)" "false"
check "set refused on corrupt file" set_refused
sleep 0.5
expect "corrupt file left untouched" "$(cat "$cfg")" '{ "version": 1, '

echo "config-service: unsupported versions"
printf '{ "version": 99 }\n' >"$cfg"
wait_for "newer version degrades" bash -c "qs ipc --pid $qs_pid call config status | grep -q 'newer than supported'"
check "set refused on newer version" set_refused
printf '{ "version": 0 }\n' >"$cfg"
wait_for "missing migration degrades" bash -c "qs ipc --pid $qs_pid call config status | grep -q 'no migration from version 0'"

echo "config-service: recovery"
rm -f "$cfg"
wait_for "deleting the file returns to ready" status_is "ready"

if grep -E ' (ERROR|CRIT|FATAL)( |:)' "$log" >&2; then fail "errors in quickshell log"; fi

if [[ $failures -gt 0 ]]; then
    echo "config-service: $failures failure(s); log: $log" >&2
    exit 1
fi
echo "config-service: all checks passed"
