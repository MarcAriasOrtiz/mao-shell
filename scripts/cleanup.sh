#!/usr/bin/env bash
# Measures what can be freed on the disk, and frees what is chosen. Only the
# places listed below are ever touched, never a folder given by hand.
#
#   safe   made again by itself: caches of applications, thumbnails, logs of
#          more than two weeks, crash dumps of more than one week
#   deep   old package files, packages nothing needs, AUR builds, the trash
#
# The cache of a running application is left alone. What belongs to the system
# is shown as a command, and sudo asks for the password.
#
# Usage: mao-shell cleanup [scan]          what there is
#        mao-shell cleanup clean ID...     frees those, after asking
#   --plain     scan: "id level owner state bytes" with tabs
#               clean: "freed|busy|failed id bytes" with tabs
#   --yes       does not ask (mao-shell already did)
#   --dry-run   shows what it would do

set -euo pipefail

# Tests and nested sessions: another tree, with home/ and var/, without sudo.
root="${MAO_SHELL_CLEANUP_ROOT:-}"
if [[ -n "$root" ]]; then
    home="$root/home" cache="$root/home/.cache" data="$root/home/.local/share"
else
    home="${HOME:-}" cache="${XDG_CACHE_HOME:-${HOME:-}/.cache}" data="${XDG_DATA_HOME:-${HOME:-}/.local/share}"
fi
history_file="${XDG_STATE_HOME:-${HOME:-}/.local/state}/mao-shell/cleanups.tsv"
journal="$root/var/log/journal" dumps="$root/var/lib/systemd/coredump"
ids=(spotify brave firefox chrome chromium thumbnails wallust devtools logs crashes builds packages orphans trash)
action=scan plain=0 yes=0 dry_run=0 chosen=()

say() { echo "cleanup: $*" >&2; }
die() { say "$*"; exit 1; }

while [[ $# -gt 0 ]]; do
    case "$1" in
    --plain) plain=1 ;;
    --yes) yes=1 ;;
    --dry-run) dry_run=1 ;;
    -h | --help) sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    scan | clean) action="$1" ;;
    -*) die "unknown option $1" ;;
    *) chosen+=("$1") ;;
    esac
    shift
done
[[ $EUID -ne 0 ]] || die "run it as your user; it asks for sudo itself"
for dir in "$home" "$cache" "$data"; do
    [[ "$dir" == /?* ]] || die "the home folder is not known"
done

# What each one is: level, owner, folders, programs that must not be running.
describe() {
    level=safe owner=user folders=() programs=""
    case "$1" in
    spotify) folders=("$cache/spotify/Data") programs="spotify" ;;
    brave) folders=("$cache/BraveSoftware") programs="brave" ;;
    firefox) folders=("$cache/mozilla") programs="firefox" ;;
    chrome) folders=("$cache/google-chrome") programs="chrome" ;;
    chromium) folders=("$cache/chromium") programs="chromium" ;;
    thumbnails) folders=("$cache/thumbnails") ;;
    wallust) folders=("$cache/wallust") programs="wallust" ;;
    devtools) folders=("$cache/go-build" "$cache/uv" "$cache/pip" "$home/.npm/_cacache") programs="go|uv|uvx|pip3?|npm.*" ;;
    logs | crashes) owner=root ;;
    builds) level=deep folders=("$cache/yay") programs="yay|makepkg" ;;
    packages | orphans) level=deep owner=root programs="pacman|yay" ;;
    trash) level=deep folders=("$data/Trash/files" "$data/Trash/info") ;;
    *) return 1 ;;
    esac
}

total() { awk '{ s += $1 } END { printf "%.0f\n", s }'; }

old_dumps() { find "$dumps" -xdev -maxdepth 1 -type f -name 'core.*' -mtime +7 "$@" 2>/dev/null || true; }
old_packages() {
    command -v paccache >/dev/null || return 0
    { paccache -dvvzk2 || true; paccache -dvvzuk0 || true; } 2>/dev/null | { grep -z '^/.*\.pkg\.tar' || true; } | sort -zu
}
orphans() { pacman -Qdtq 2>/dev/null || true; }

# Bytes on the disk of what cleaning $1 would remove.
measure() {
    describe "$1"
    local -a found=()
    local dir
    case "$1" in
    logs) { find "$journal" -xdev -type f -name '*@*.journal*' -mtime +14 -printf '%k\n' 2>/dev/null || true; } | awk '{ s += $1 * 1024 } END { printf "%.0f\n", s }' ;;
    crashes) old_dumps -printf '%k\n' | awk '{ s += $1 * 1024 } END { printf "%.0f\n", s }' ;;
    packages) old_packages | { xargs -0r stat -c '%s' -- 2>/dev/null || true; } | total ;;
    orphans)
        mapfile -t found < <(orphans)
        [[ ${#found[@]} -gt 0 ]] || { echo 0; return; }
        { LC_ALL=C pacman -Qi -- "${found[@]}" 2>/dev/null || true; } | awk -F: '/^Installed Size/ {
            split($2, v, " "); m = 1
            if (v[2] == "KiB") m = 1024; if (v[2] == "MiB") m = 1048576; if (v[2] == "GiB") m = 1073741824
            s += v[1] * m } END { printf "%.0f\n", s }'
        ;;
    *)
        # A folder that is a link is another place: not followed.
        for dir in "${folders[@]}"; do [[ -d "$dir" && ! -L "$dir" ]] && found+=("$dir"); done
        [[ ${#found[@]} -gt 0 ]] || { echo 0; return; }
        # The folders themselves stay, and do not count.
        { find "${found[@]}" -xdev -mindepth 1 -maxdepth 1 -print0 2>/dev/null || true; } \
            | { du -scx --block-size=1 --files0-from=- 2>/dev/null || true; } | tail -1 | total
        ;;
    esac
}

busy() {
    describe "$1"
    [[ -n "$programs" ]] && pgrep -u "$EUID,0" -x "$programs" >/dev/null 2>&1
}

human() { numfmt --to=iec --suffix=B -- "$1"; }

as_root() {
    local -a command=("$@")
    [[ -n "$root" ]] || command=(sudo "$@")
    echo "+ ${command[*]}" >&2
    [[ $dry_run -eq 1 ]] || "${command[@]}" >&2
}

remove() {
    describe "$1"
    local -a found=()
    local dir
    case "$1" in
    logs) as_root journalctl --rotate --vacuum-time=2weeks ;;
    crashes) as_root find "$dumps" -xdev -maxdepth 1 -type f -name 'core.*' -mtime +7 -delete ;;
    # Two versions of what is installed stay, to go back to.
    packages) as_root paccache -rk2 && as_root paccache -ruk0 ;;
    orphans)
        mapfile -t found < <(orphans)
        # pacman lists them and asks by itself.
        [[ ${#found[@]} -eq 0 ]] || as_root pacman -Rns -- "${found[@]}"
        ;;
    *)
        for dir in "${folders[@]}"; do
            [[ -d "$dir" && ! -L "$dir" ]] || continue
            if [[ $dry_run -eq 1 ]]; then echo "+ empty $dir" >&2; continue; fi
            # Go keeps its files read-only.
            find "$dir" -xdev -mindepth 1 -type d ! -perm -u+w -exec chmod u+w -- {} + 2>/dev/null || true
            find "$dir" -xdev -mindepth 1 -delete || return 1
        done
        [[ "$1" != trash || $dry_run -eq 1 ]] || rm -f -- "$data/Trash/directorysizes"
        ;;
    esac
}

if [[ $action == scan ]]; then
    [[ ${#chosen[@]} -eq 0 ]] || die "scan takes no names"
    for id in "${ids[@]}"; do
        bytes="$(measure "$id")"
        [[ "$bytes" =~ ^[0-9]+$ && "$bytes" -gt 0 ]] || continue
        describe "$id"
        state=ready
        ! busy "$id" || state=busy
        if [[ $plain -eq 1 ]]; then
            printf '%s\t%s\t%s\t%s\t%s\n' "$id" "$level" "$owner" "$state" "$bytes"
        else
            printf '%-12s %-5s %8s%s%s\n' "$id" "$level" "$(human "$bytes")" \
                "$([[ $owner == root ]] && echo '  asks for the password')" "$([[ $state == busy ]] && echo '  in use now')"
        fi
    done
    exit 0
fi

[[ ${#chosen[@]} -gt 0 ]] || die "clean what? (mao-shell cleanup shows the names)"
for id in "${chosen[@]}"; do
    describe "$id" || die "unknown name $id; nothing was removed"
    [[ $owner == user || -n "$root" || $dry_run -eq 1 || -t 0 ]] || die "$id needs a terminal; nothing was removed"
done
if [[ $yes -eq 0 && $dry_run -eq 0 ]]; then
    for id in "${chosen[@]}"; do printf '%-12s %8s\n' "$id" "$(human "$(measure "$id")")" >&2; done
    read -r -p "Remove this for good? [y/N] " answer || answer=""
    [[ "$answer" =~ ^[yYsS]$ ]] || die "nothing was removed"
fi

failed=0 sum=0
for id in "${chosen[@]}"; do
    result=freed freed=0
    if busy "$id"; then
        result=busy
    else
        before="$(measure "$id")"
        remove "$id" || { result=failed; failed=1; }
        [[ $dry_run -eq 1 ]] || freed=$((before - $(measure "$id")))
        ((freed >= 0)) || freed=0
    fi
    sum=$((sum + freed))
    if [[ $plain -eq 1 ]]; then
        printf '%s\t%s\t%s\n' "$result" "$id" "$freed"
    else
        case $result in
        busy) echo "$id: in use now, left alone" ;;
        failed) echo "$id: could not be finished, freed $(human "$freed")" ;;
        *) echo "$id: freed $(human "$freed")" ;;
        esac
    fi
    if ((freed > 0)); then
        mkdir -p "$(dirname "$history_file")"
        printf '%s\t%s\t%s\n' "$(date +%s)" "$id" "$freed" >>"$history_file"
    fi
done
[[ $plain -eq 1 ]] || echo "total: $(human "$sum")"
exit "$failed"
