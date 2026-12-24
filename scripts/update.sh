#!/usr/bin/env bash
# Changes the installed mao-shell to the latest release, or back to the one
# before. If the new one does not stay up, the one before comes back by itself.
#
# Usage: mao-shell update [--check | X.Y.Z] [--dry-run]
#        mao-shell rollback [--dry-run]

set -euo pipefail

here="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
home="${MAO_SHELL_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/mao-shell}"
# Not $XDG_RUNTIME_DIR/mao-shell: the shell keeps its own things there.
state="${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR is not set}/mao-shell-session"
settle="${MAO_SHELL_SETTLE:-6}"
mode=update
dry_run=0
args=()

for arg in "$@"; do
    case "$arg" in
    --check) mode=check ;;
    --rollback) mode=rollback ;;
    --dry-run) dry_run=1 ;;
    -h | --help) sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) args+=("$arg") ;;
    esac
done

say() { echo "update: $*"; }
version_of() { cat "$home/$1/VERSION" 2>/dev/null || true; }
[[ -n "$(version_of current)" ]] || { say "mao-shell is not installed (scripts/install.sh)" >&2; exit 1; }

swap() {
    local now before
    now="$(readlink "$home/current")"
    before="$(readlink "$home/previous")"
    ln -sfn "$before" "$home/.current.new"
    mv -Tf "$home/.current.new" "$home/current"
    ln -sfn "$now" "$home/previous"
}

running() { [[ -s "$state/supervisor.pid" ]] && kill -0 "$(cat "$state/supervisor.pid")" 2>/dev/null; }

# Restarts it and looks whether the new one loads and stays up.
restart_well() {
    local pid
    "$home/current/scripts/mao-shell.sh" restart
    sleep "$settle"
    pid="$(cat "$state/qs.pid" 2>/dev/null || true)"
    [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null && grep -q "Configuration Loaded" "$state/qs.log"
}

if [[ $mode = rollback ]]; then
    [[ -n "$(version_of previous)" ]] || { say "there is no release before this one" >&2; exit 1; }
    [[ $dry_run -eq 1 ]] && { say "would go back to $(version_of previous)"; exit 0; }
    swap
    say "back to $(version_of current)"
    if running; then "$home/current/scripts/mao-shell.sh" restart; fi
    exit 0
fi

before="$(version_of current)"
if [[ $mode = check || $dry_run -eq 1 ]]; then
    "$here/install.sh" --dry-run "${args[@]}"
    exit 0
fi
older="$(version_of previous)"
MAO_SHELL_KEEP="$older" "$here/install.sh" "${args[@]}"
after="$(version_of current)"
if [[ "$before" = "$after" ]]; then
    say "already at $after"
    exit 0
fi
if running && ! restart_well; then
    say "$after does not start: back to $before" >&2
    cp -f "$state/qs.log" "$state/qs.log.$after" 2>/dev/null || true
    swap
    rm -f "$home/previous"
    [[ -n "$older" && -d "$home/releases/$older" ]] && ln -sfn "releases/$older" "$home/previous"
    [[ "$after" = "$older" ]] || rm -rf "$home/releases/$after"
    "$home/current/scripts/mao-shell.sh" restart
    exit 1
fi
say "$before → $after"
