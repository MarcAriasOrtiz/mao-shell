#!/usr/bin/env bash
# Try mao-shell in the running Hyprland session, without installing it.
#
# Pauses Waybar (and Dunst, unless --keep-notifications) and starts mao-shell
# from this project. Nothing is installed and no configuration file is
# changed: scripts/close_test.sh stops mao-shell, undoes its live Hyprland
# changes (hyprctl reload) and starts again what was paused.
#
# Usage: scripts/test_shell.sh [--keep-notifications] [--dry-run]

set -euo pipefail

project="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
state="${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR is not set}/mao-shell-test"
keep_notifications=0
dry_run=0

for arg in "$@"; do
    case "$arg" in
    --keep-notifications) keep_notifications=1 ;;
    --dry-run) dry_run=1 ;;
    -h | --help)
        sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'
        exit 0
        ;;
    *)
        echo "test_shell: unknown option $arg" >&2
        exit 2
        ;;
    esac
done

run() {
    echo "+ $*"
    [ "$dry_run" = 1 ] || "$@"
}

if [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] || [ -z "${WAYLAND_DISPLAY:-}" ]; then
    echo "test_shell: not inside a Hyprland session" >&2
    exit 1
fi
if ! command -v qs >/dev/null; then
    echo "test_shell: qs (Quickshell) is not installed" >&2
    exit 1
fi
if [ -f "$state/qs.pid" ] && kill -0 "$(cat "$state/qs.pid")" 2>/dev/null; then
    echo "test_shell: mao-shell is already being tried (pid $(cat "$state/qs.pid")); stop it with scripts/close_test.sh" >&2
    exit 1
fi

run mkdir -p "$state"
paused=()

# Waybar: its place is mao-shell's bar.
if pgrep -x waybar >/dev/null; then
    paused+=(waybar)
    run pkill -x waybar
fi

# Dunst: it owns the notifications, so mao-shell could not show them.
if [ "$keep_notifications" = 0 ] && pgrep -x dunst >/dev/null; then
    paused+=(dunst)
    run pkill -x dunst
fi

if [ "$dry_run" = 0 ]; then
    printf '%s\n' "${paused[@]}" >"$state/paused"
    # Let the paused ones let go of their names before mao-shell starts.
    for name in "${paused[@]}"; do
        for _ in 1 2 3 4 5 6 7 8 9 10; do
            pgrep -x "$name" >/dev/null || break
            sleep 0.2
        done
    done
fi

echo "+ qs -p $project (log: $state/qs.log)"
if [ "$dry_run" = 0 ]; then
    setsid qs -p "$project" >"$state/qs.log" 2>&1 </dev/null &
    echo $! >"$state/qs.pid"
    sleep 2
    if ! kill -0 "$(cat "$state/qs.pid")" 2>/dev/null; then
        echo "test_shell: mao-shell did not start; see $state/qs.log. Undoing:" >&2
        "$project/scripts/close_test.sh"
        exit 1
    fi
    echo "mao-shell is running (pid $(cat "$state/qs.pid")). To go back: $project/scripts/close_test.sh"
fi
