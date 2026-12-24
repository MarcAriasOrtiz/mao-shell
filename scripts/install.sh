#!/usr/bin/env bash
# Installs a release of mao-shell for this user, beside the project's folder.
#
#   ~/.local/share/mao-shell/releases/X.Y.Z   the files of each release
#   ~/.local/share/mao-shell/current          link to the one in use
#   ~/.local/share/mao-shell/previous         link to the one before
#   ~/.local/bin/mao-shell                    the command (mao-shell help)
#
# Your settings (~/.config/mao-shell) are kept; a copy goes to
# ~/.local/state/mao-shell/backups before the version changes. Hyprland's
# files are never changed: docs/INSTALL.md says what to add to them.
#
# Usage: scripts/install.sh [X.Y.Z] [--dry-run]   (default: the latest release)
#
# Environment: MAO_SHELL_SOURCE (git repository), MAO_SHELL_HOME, MAO_SHELL_BIN.

set -euo pipefail

source_url="${MAO_SHELL_SOURCE:-https://github.com/MarcAriasOrtiz/mao-shell.git}"
home="${MAO_SHELL_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/mao-shell}"
bin="${MAO_SHELL_BIN:-$HOME/.local/bin}"
config="${XDG_CONFIG_HOME:-$HOME/.config}/mao-shell"
backups="${XDG_STATE_HOME:-$HOME/.local/state}/mao-shell/backups"
version=""
dry_run=0

say() { echo "install: $*"; }
die() { echo "install: $*" >&2; exit 1; }

for arg in "$@"; do
    case "$arg" in
    --dry-run) dry_run=1 ;;
    -h | --help) sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) version="${arg#v}" ;;
    esac
done

for tool in git qs hyprctl; do
    command -v "$tool" >/dev/null || die "$tool is not installed"
done

export GIT_TERMINAL_PROMPT=0
if [[ -z "$version" ]]; then
    tags="$(timeout 30 git ls-remote --tags --refs "$source_url" 'v*')" || die "could not read the releases of $source_url"
    version="$(sed -n 's|.*refs/tags/v\([0-9]*\.[0-9]*\.[0-9]*\)$|\1|p' <<<"$tags" | sort -V | tail -1)"
fi
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "not a release: '$version'"

current="$(cat "$home/current/VERSION" 2>/dev/null || true)"
target="$home/releases/$version"
if [[ $dry_run -eq 1 ]]; then
    say "would install $version in $target (now: ${current:-none})"
    exit 0
fi

mkdir -p "$home/releases" "$bin"
if [[ ! -f "$target/shell.qml" ]]; then
    say "downloading $version"
    new="$(mktemp -d "$home/releases/.new.XXXXXX")"
    trap 'rm -rf "$new"' EXIT
    timeout 180 git -c advice.detachedHead=false clone -q --depth 1 --branch "v$version" "$source_url" "$new/app" || die "could not download v$version"
    [[ -f "$new/app/shell.qml" && -x "$new/app/scripts/mao-shell.sh" ]] || die "v$version cannot be installed (no shell.qml or scripts/mao-shell.sh)"
    [[ "$(cat "$new/app/VERSION")" = "$version" ]] || die "v$version says it is $(cat "$new/app/VERSION")"
    rm -rf "$new/app/.git"
    mv "$new/app" "$target"
fi

if [[ "$current" != "$version" ]]; then
    if [[ -f "$config/config.json" ]]; then
        mkdir -p "$backups"
        copy="$backups/config-before-$version-$(date +%Y%m%d-%H%M%S).json"
        cp -p "$config/config.json" "$copy"
        say "settings copied to $copy"
    fi
    [[ -n "$current" ]] && ln -sfn "releases/$current" "$home/previous"
    ln -sfn "releases/$version" "$home/.current.new"
    mv -Tf "$home/.current.new" "$home/current"
fi

link="$bin/mao-shell"
if [[ -e "$link" || -L "$link" ]] && [[ "$(readlink "$link")" != "$home/current/scripts/mao-shell.sh" ]]; then
    say "$link is not ours: left as it is"
else
    ln -sfn "$home/current/scripts/mao-shell.sh" "$link"
fi

# Only the release in use and the one before are kept.
# (update.sh asks for one more until the new one is seen to run.)
keep="${MAO_SHELL_KEEP:-} $(cat "$home/current/VERSION") $(cat "$home/previous/VERSION" 2>/dev/null || true)"
for dir in "$home"/releases/*/; do
    name="$(basename "$dir")"
    [[ " $keep " == *" $name "* ]] || { rm -rf "$dir"; say "removed the old $name"; }
done
say "$version installed"
