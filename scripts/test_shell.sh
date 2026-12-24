#!/usr/bin/env bash
# Try mao-shell in the running Hyprland session, without installing it.
#
# Pauses the installed mao-shell, or Waybar (and Dunst, unless --keep-notifications), binds keys to
# mao-shell (launcher, wallpapers, screenshot, dashboard, settings, power menu,
# lock) live and starts mao-shell
# from this project. Nothing is installed and no configuration file is
# changed: scripts/close_test.sh stops mao-shell, undoes its live Hyprland
# changes (hyprctl reload) and starts again what was paused.
#
# --wallpapers DIR: the wallpaper folder for this try only (not saved).
#
# Usage: scripts/test_shell.sh [--keep-notifications] [--wallpapers DIR] [--dry-run]

set -euo pipefail

project="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
state="${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR is not set}/mao-shell-test"
keep_notifications=0
dry_run=0
wallpapers=""

while [ $# -gt 0 ]; do
    arg="$1"
    shift
    case "$arg" in
    --keep-notifications) keep_notifications=1 ;;
    --wallpapers)
        wallpapers="$(realpath -e -- "${1:?--wallpapers needs a folder}")"
        shift
        if [ ! -d "$wallpapers" ]; then
            echo "test_shell: $wallpapers is not a folder" >&2
            exit 2
        fi
        ;;
    --dry-run) dry_run=1 ;;
    -h | --help)
        sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'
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

# The installed mao-shell (scripts/install.sh): two at once would share the
# settings file, the notifications and the keys.
installed="${XDG_DATA_HOME:-$HOME/.local/share}/mao-shell/current/scripts/mao-shell.sh"
if [ -x "$installed" ] && "$installed" status >/dev/null; then
    paused+=(mao-shell)
    run "$installed" stop --bare
fi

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

# Keys for mao-shell during the try, live only: hyprctl reload (close_test.sh)
# gives back the configuration's own. Each key's bind is removed first.
binds=(
    "SUPER + R=launcher"
    "SUPER + D=wallpapers"
    "Print=screenshot"
    "SUPER + A=dashboard"
    "SUPER + I=settings"
    "SUPER + ESCAPE=power-menu"
    "SUPER + L=lock"
)
lua="(function()"
for entry in "${binds[@]}"; do
    lua+=" hl.unbind(\"${entry%%=*}\") hl.bind(\"${entry%%=*}\", hl.dsp.global(\"mao-shell:${entry#*=}\"))"
    echo "  ${entry%%=*} → mao-shell ${entry#*=}"
done
lua+=" end)()"
run hyprctl eval "$lua"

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
    if [ -n "$wallpapers" ]; then
        pid="$(cat "$state/qs.pid")"
        for _ in 1 2 3 4 5 6 7 8 9 10; do
            qs ipc --pid "$pid" call config set wallpaper.directory "\"$wallpapers\"" >/dev/null 2>&1 && break
            sleep 0.5
        done
        echo "wallpapers for this try: $wallpapers"
    fi
    echo "mao-shell is running (pid $(cat "$state/qs.pid")). To go back: $project/scripts/close_test.sh"
fi
