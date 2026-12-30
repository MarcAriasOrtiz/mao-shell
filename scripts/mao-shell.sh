#!/usr/bin/env bash
# mao-shell of every day: the installed release, not the project's folder.
#
# Usage: mao-shell COMMAND [--dry-run]
#   start      start it (Hyprland's autostart); ends Waybar and Dunst, whose place it takes
#   stop       stop it and go back to Waybar and Dunst
#   restart    start it again, with the installed version
#   status     installed version, previous one, and whether it is running
#   log        its log
#   update     install the latest release and restart (update.sh; also --check)
#   rollback   go back to the release before (update.sh --rollback)
#   login-theme  install|uninstall|status: the login screen (login-theme.sh; asks for sudo)
#   boot-theme   apply|revert|status: the look of rEFInd's menu (boot-theme.sh; asks for sudo)
#   cleanup      [scan]|clean ID...: what can be freed on the disk (cleanup.sh)
#
# While it runs, it is started again if it ends by itself. When it ends three
# times within a minute each, Waybar and Dunst are started instead.
#
# Environment: MAO_SHELL_HOME (default ~/.local/share/mao-shell),
# MAO_SHELL_FALLBACK (default "waybar dunst").

set -uo pipefail

self="$(readlink -f "${BASH_SOURCE[0]}")"
home="${MAO_SHELL_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/mao-shell}"
# Not $XDG_RUNTIME_DIR/mao-shell: the shell keeps its own things there.
state="${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR is not set}/mao-shell-session"
read -ra fallback <<<"${MAO_SHELL_FALLBACK:-waybar dunst}"
log="$state/qs.log"
short_run=60
max_short_runs=3

say() { echo "mao-shell: $*"; }
alive() { [[ -s "$1" ]] && kill -0 "$(cat "$1")" 2>/dev/null; }

# In the running Hyprland session (not after a logout).
in_session() { hyprctl version >/dev/null 2>&1; }

end_fallback() {
    local name
    for name in "${fallback[@]}"; do
        pkill -u "$UID" -x "$name" || continue
        say "ended $name"
        for _ in $(seq 1 20); do pgrep -u "$UID" -x "$name" >/dev/null || break; sleep 0.1; done
    done
}

start_fallback() {
    local name
    hyprctl reload >/dev/null 2>&1
    for name in "${fallback[@]}"; do
        pgrep -u "$UID" -x "$name" >/dev/null && continue
        command -v "$name" >/dev/null || continue
        say "started $name"
        setsid "$name" >/dev/null 2>&1 </dev/null &
    done
}

# Keeps mao-shell running; ends when asked to (stop), at logout, or after
# too many short runs.
supervise() {
    local short=0 began pid
    echo $$ >"$state/supervisor.pid"
    trap 'rm -f "$state/supervisor.pid" "$state/qs.pid"' EXIT
    while true; do
        [[ -e "$state/stop" ]] && return 0
        [[ -s "$log" ]] && mv -f "$log" "$log.old"
        began=$SECONDS
        # The real folder: an update changes the link, never the files in use.
        qs --no-color -p "$(readlink -f "$home/current")" >"$log" 2>&1 </dev/null &
        pid=$!
        echo "$pid" >"$state/qs.pid"
        wait "$pid"
        rm -f "$state/qs.pid"
        [[ -e "$state/stop" ]] && return 0
        if [[ -e "$state/restart" ]]; then
            rm -f "$state/restart"
            short=0
            continue
        fi
        in_session || return 0
        if ((SECONDS - began >= short_run)); then short=1; else short=$((short + 1)); fi
        if ((short >= max_short_runs)); then
            say "it ended $short times in a row; back to: ${fallback[*]}" >>"$log"
            touch "$state/failed"
            start_fallback
            command -v notify-send >/dev/null && { sleep 2; notify-send "mao-shell" "No arranca / does not start: mao-shell log, mao-shell rollback" || true; }
            return 1
        fi
        sleep 1
    done
}

start() {
    [[ -f "$home/current/shell.qml" ]] || { say "no release installed in $home (scripts/install.sh)" >&2; return 1; }
    command -v qs >/dev/null || { say "qs (Quickshell) is not installed; starting ${fallback[*]}" >&2; start_fallback; return 1; }
    if alive "$state/supervisor.pid"; then say "already running"; return 0; fi
    [[ $dry_run -eq 1 ]] && { say "would end ${fallback[*]} and start $(readlink -f "$home/current")"; return 0; }
    mkdir -p "$state"
    rm -f "$state/stop" "$state/restart" "$state/failed"
    end_fallback
    setsid "$self" supervise >/dev/null 2>&1 </dev/null &
    say "started $(cat "$home/current/VERSION")"
}

# stop [bare]: bare leaves nothing in its place (scripts/test_shell.sh).
stop() {
    [[ $dry_run -eq 1 ]] && { say "would stop${1:+ ($1)}"; return 0; }
    if alive "$state/supervisor.pid"; then
        touch "$state/stop"
        # Again and again: it may be between two runs (a restart just before).
        for _ in $(seq 1 50); do
            alive "$state/qs.pid" && kill "$(cat "$state/qs.pid")" 2>/dev/null
            alive "$state/supervisor.pid" || break
            sleep 0.1
        done
        if alive "$state/supervisor.pid"; then say "it did not stop" >&2; return 1; fi
        say "stopped"
    fi
    [[ "${1:-}" = bare ]] || start_fallback
}

restart() {
    alive "$state/supervisor.pid" || { start; return; }
    [[ $dry_run -eq 1 ]] && { say "would restart"; return 0; }
    touch "$state/restart"
    alive "$state/qs.pid" && kill "$(cat "$state/qs.pid")"
    say "restarted with $(cat "$home/current/VERSION")"
}

status() {
    say "installed $(cat "$home/current/VERSION" 2>/dev/null || echo none), previous $(cat "$home/previous/VERSION" 2>/dev/null || echo none)"
    if alive "$state/qs.pid"; then
        say "running (pid $(cat "$state/qs.pid"))"
    elif [[ -e "$state/failed" ]]; then
        say "not running: it did not start (mao-shell log)"
        return 1
    else
        say "not running"
        return 1
    fi
}

command="${1:-status}"
[[ $# -gt 0 ]] && shift
dry_run=0
[[ " $* " == *" --dry-run "* ]] && dry_run=1

case "$command" in
start) start ;;
stop) if [[ " $* " == *" --bare "* ]]; then stop bare; else stop; fi ;;
restart) restart ;;
status) status ;;
supervise) supervise ;;
log) cat "$log" ;;
login-theme) exec "$(dirname "$self")/login-theme.sh" "$@" ;;
boot-theme) exec "$(dirname "$self")/boot-theme.sh" "$@" ;;
cleanup) exec "$(dirname "$self")/cleanup.sh" "$@" ;;
update) exec "$(dirname "$self")/update.sh" "$@" ;;
rollback) exec "$(dirname "$self")/update.sh" --rollback "$@" ;;
-h | --help | help) sed -n '2,21p' "$self" | sed 's/^# \{0,1\}//' ;;
*) say "unknown command $command (mao-shell help)" >&2; exit 2 ;;
esac
