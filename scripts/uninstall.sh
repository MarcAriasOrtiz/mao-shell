#!/usr/bin/env bash
# Removes the installed releases of mao-shell and its command, and goes back
# to Waybar and Dunst. Your settings, statistics and backups are kept, and
# Hyprland's files are not touched: take the lines of docs/INSTALL.md out.
#
# Usage: scripts/uninstall.sh [--dry-run]

set -euo pipefail

home="${MAO_SHELL_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/mao-shell}"
link="${MAO_SHELL_BIN:-$HOME/.local/bin}/mao-shell"
dry_run=0
for arg in "$@"; do
    case "$arg" in
    --dry-run) dry_run=1 ;;
    -h | --help) sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "uninstall: unknown option $arg" >&2; exit 2 ;;
    esac
done

run() {
    echo "+ $*"
    [[ $dry_run -eq 1 ]] || "$@"
}

[[ -x "$home/current/scripts/mao-shell.sh" ]] && run "$home/current/scripts/mao-shell.sh" stop
[[ "$(readlink "$link" 2>/dev/null)" = "$home/current/scripts/mao-shell.sh" ]] && run rm -f "$link"
run rm -rf "$home/releases" "$home/current" "$home/previous"
# The look given to Mao-Term, if mao-shell wrote it: its own one comes back.
look="${MAO_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/mao-term}/desktop.toml"
[[ -f "$look" && "$(head -n 1 -- "$look")" = "# Written by mao-shell "* ]] && run rm -f -- "$look"
echo "uninstall: done; settings kept in ${XDG_CONFIG_HOME:-$HOME/.config}/mao-shell"
