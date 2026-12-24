#!/usr/bin/env bash
# Ends a try of mao-shell started with scripts/test_shell.sh: stops mao-shell,
# undoes its live Hyprland changes (gaps, borders, window rules) with
# hyprctl reload, and starts again what test_shell.sh paused.
#
# Usage: scripts/close_test.sh [--dry-run]

set -uo pipefail

project="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
state="${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR is not set}/mao-shell-test"
dry_run=0

for arg in "$@"; do
    case "$arg" in
    --dry-run) dry_run=1 ;;
    -h | --help)
        sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'
        exit 0
        ;;
    *)
        echo "close_test: unknown option $arg" >&2
        exit 2
        ;;
    esac
done

run() {
    echo "+ $*"
    [ "$dry_run" = 1 ] || "$@"
}

# mao-shell: the one started by test_shell.sh, and any other of this project
# on this display.
if [ -f "$state/qs.pid" ] && kill -0 "$(cat "$state/qs.pid")" 2>/dev/null; then
    run kill "$(cat "$state/qs.pid")"
fi
for pid in $(pgrep -f "^qs -p $project\$"); do
    if grep -qzx "WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-}" "/proc/$pid/environ" 2>/dev/null; then
        run kill "$pid"
    fi
done
[ "$dry_run" = 1 ] || sleep 1

# Hyprland back to its own configuration.
if command -v hyprctl >/dev/null && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    run hyprctl reload
fi

# What was paused, if it is not running again already.
paused=()
[ -f "$state/paused" ] && mapfile -t paused <"$state/paused"
for name in "${paused[@]}"; do
    [ -n "$name" ] || continue
    if [ "$name" = mao-shell ]; then
        run "${XDG_DATA_HOME:-$HOME/.local/share}/mao-shell/current/scripts/mao-shell.sh" start
        continue
    fi
    if pgrep -x "$name" >/dev/null; then
        continue
    fi
    echo "+ $name &"
    [ "$dry_run" = 1 ] || setsid "$name" >/dev/null 2>&1 </dev/null &
done

if [ "$dry_run" = 0 ]; then
    rm -f "$state/qs.pid" "$state/paused"
fi
echo "Back to your usual desktop."
