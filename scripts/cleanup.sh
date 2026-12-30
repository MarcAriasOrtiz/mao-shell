#!/usr/bin/env bash
# Measures what can be freed on the disk, and frees what is chosen. Only the
# places listed below are ever emptied, never a folder given by hand.
#
#   safe   made again by itself: caches of applications, thumbnails, logs of
#          more than two weeks, crash dumps of more than one week
#   deep   old package files, packages nothing needs, AUR builds, the trash
#
# The cache of a running application is left alone. What belongs to the system
# is shown as a command, and sudo asks for the password.
#
# Usage: mao-shell cleanup [scan]          what there is
#        mao-shell cleanup show ID         what one of them is made of
#        mao-shell cleanup clean ID...     frees those, after asking
#        mao-shell cleanup large           files of more than 100 MB in the home
#        mao-shell cleanup discard FILE... moves some of those to the trash
#   --plain     scan: "id level owner state bytes" with tabs, and "disk used size"
#               show: "bytes name", largest first
#               clean: "freed|busy|failed id bytes", and before it "progress id
#               bytes" for each part
#               large: "bytes time path", each ended by a null; discard:
#               "moved|busy|failed bytes" for each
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
# pacman, paccache and journalctl know nothing of another tree: there they are
# only used when the test has put stand-ins in their place.
own_tools=1
[[ -z "$root" || "${MAO_SHELL_CLEANUP_STUBS:-}" == 1 ]] || own_tools=0
history_file="${XDG_STATE_HOME:-${HOME:-}/.local/state}/mao-shell/cleanups.tsv"
journal="$root/var/log/journal" dumps="$root/var/lib/systemd/coredump"
ids=(spotify brave firefox chrome chromium thumbnails wallust devtools logs crashes builds packages orphans trash)
large_from=100M large_bytes=104857600
action=scan named=0 plain=0 yes=0 dry_run=0 chosen=()

say() { echo "cleanup: $*" >&2; }
die() { say "$*"; exit 1; }

while [[ $# -gt 0 ]]; do
    case "$1" in
    --plain) plain=1 ;;
    --yes) yes=1 ;;
    --dry-run) dry_run=1 ;;
    -h | --help) sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    --) shift; chosen+=("$@"); break ;;
    scan | show | clean | large | discard)
        # A file may have one of these names.
        if [[ ${#chosen[@]} -eq 0 && $named -eq 0 ]]; then action="$1" named=1; else chosen+=("$1"); fi
        ;;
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
    [[ $own_tools -eq 1 ]] && command -v paccache >/dev/null || return 0
    { paccache -dvvzk2 || true; paccache -dvvzuk0 || true; } 2>/dev/null | { grep -z '^/.*\.pkg\.tar' || true; } | sort -zu
}
orphans() { [[ $own_tools -eq 0 ]] || pacman -Qdtq 2>/dev/null || true; }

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
    [[ $own_tools -eq 1 || "$1" == find ]] || return 1
    [[ -n "$root" ]] || command=(sudo "$@")
    echo "+ ${command[*]}" >&2
    [[ $dry_run -eq 1 ]] || "${command[@]}" >&2
}

# Reads the KiB of each thing removed and tells about every hundredth of $2.
progress() {
    if [[ $plain -eq 0 ]]; then cat >/dev/null; return; fi
    awk -v id="$1" -v step="$(($2 / 100 + 1))" '
        function tell() { if (sum > 0) { printf "progress\t%s\t%.0f\n", id, sum; fflush() } sum = 0 }
        { sum += $1 * 1024; if (sum >= step) tell() }
        END { tell() }'
}

# One line per thing: bytes and name.
contents() {
    describe "$1"
    local -a found=()
    local dir
    case "$1" in
    logs) find "$journal" -xdev -type f -name '*@*.journal*' -mtime +14 -printf '%k\t%f\n' 2>/dev/null | awk -F'\t' -v OFS='\t' '{ $1 *= 1024 } 1' ;;
    crashes) old_dumps -printf '%k\t%f\n' | awk -F'\t' -v OFS='\t' '{ $1 *= 1024 } 1' ;;
    packages) old_packages | xargs -0r stat --printf '%s\t%n\n' -- 2>/dev/null | sed 's|\t.*/|\t|' ;;
    orphans)
        mapfile -t found < <(orphans)
        [[ ${#found[@]} -gt 0 ]] || return 0
        LC_ALL=C pacman -Qi -- "${found[@]}" 2>/dev/null | awk -F' *: *' '
            /^Name/ { name = $2 }
            /^Installed Size/ {
                split($2, v, " "); m = 1
                if (v[2] == "KiB") m = 1024; if (v[2] == "MiB") m = 1048576; if (v[2] == "GiB") m = 1073741824
                printf "%.0f\t%s\n", v[1] * m, name }'
        ;;
    trash) [[ ! -d "$data/Trash/files" || -L "$data/Trash/files" ]] || find "$data/Trash/files" -xdev -mindepth 1 -maxdepth 1 -print0 | du -sx --block-size=1 --files0-from=- | sed 's|\t.*/|\t|' ;;
    builds) [[ ! -d "$cache/yay" || -L "$cache/yay" ]] || find "$cache/yay" -xdev -mindepth 1 -maxdepth 1 -print0 | du -sx --block-size=1 --files0-from=- | sed 's|\t.*/|\t|' ;;
    *)
        for dir in "${folders[@]}"; do
            [[ ! -d "$dir" || -L "$dir" ]] || du -sx --block-size=1 -- "$dir" 2>/dev/null | sed "s|\t$home/|\t~/|"
        done
        ;;
    esac
}

# Removes $1, of $2 bytes.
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
            find "$dir" -xdev -mindepth 1 -printf '%k\n' -delete | progress "$1" "$2" || return 1
        done
        [[ "$1" != trash || $dry_run -eq 1 ]] || rm -f -- "$data/Trash/directorysizes"
        ;;
    esac
}

# Hidden folders hold the settings and data of applications: neither listed nor
# taken. Links are not followed.
large_files() { find "$home" -xdev -mindepth 1 -name '.*' -prune -o -type f -size "+$large_from" -printf '%s\t%T@\t%p\0' 2>/dev/null || true; }

if [[ $action == large ]]; then
    [[ ${#chosen[@]} -eq 0 ]] || die "large takes no names"
    if [[ $plain -eq 1 ]]; then
        large_files | sort -zrn
    else
        large_files | sort -zrn | while IFS=$'\t' read -r -d '' bytes _ path; do printf '%8s  %q\n' "$(human "$bytes")" "$path"; done
    fi
    exit 0
fi

# Whether $1 is one of large_files, still.
is_large() {
    local inside="${1#"$home"/}"
    [[ "$1" == "$home"/* && "/$inside" != */.* && -f "$1" && ! -L "$1" ]] || return 1
    # No folder on the way is a link to another place.
    [[ "$(realpath -e -- "$1")" == "$(realpath -e -- "$home")/$inside" ]] || return 1
    [[ "$(stat -c '%s' -- "$1")" -gt $large_bytes ]]
}

if [[ $action == discard ]]; then
    command -v gio >/dev/null || die "gio is needed to use the trash; nothing was moved"
    [[ ${#chosen[@]} -gt 0 ]] || die "discard which files? (mao-shell cleanup large shows them)"
    for path in "${chosen[@]}"; do is_large "$path" || die "not a large file of the home folder: $path; nothing was moved"; done
    if [[ $yes -eq 0 && $dry_run -eq 0 ]]; then
        printf '%q\n' "${chosen[@]}" >&2
        read -r -p "Move these to the trash? [y/N] " answer || answer=""
        [[ "$answer" =~ ^[yYsS]$ ]] || die "nothing was moved"
    fi
    failed=0
    for path in "${chosen[@]}"; do
        bytes="$(stat -c '%s' -- "$path" 2>/dev/null || echo 0)" result=moved
        if [[ $dry_run -eq 1 ]]; then
            echo "+ gio trash $path" >&2
            continue
        elif command -v fuser >/dev/null && fuser -s "$path" 2>/dev/null; then
            result=busy
        elif ! is_large "$path" || ! HOME="$home" XDG_DATA_HOME="$data" gio trash -- "$path" >&2; then
            result=failed failed=1
        fi
        if [[ $plain -eq 1 ]]; then printf '%s\t%s\n' "$result" "$bytes"; else echo "$result: $path"; fi
    done
    exit "$failed"
fi

if [[ $action == show ]]; then
    [[ ${#chosen[@]} -eq 1 ]] || die "show one of them"
    describe "${chosen[0]}" || die "show which one? (mao-shell cleanup shows the names)"
    # No pipe into head: sort would be cut off and count as a failure.
    { contents "${chosen[0]}" || true; } | sort -rn | awk -F'\t' 'NR <= 200' | while IFS=$'\t' read -r bytes name; do
        if [[ $plain -eq 1 ]]; then printf '%s\t%s\n' "$bytes" "$name"; else printf '%8s  %s\n' "$(human "$bytes")" "$name"; fi
    done
    exit 0
fi

if [[ $action == scan ]]; then
    [[ ${#chosen[@]} -eq 0 ]] || die "scan takes no names"
    [[ $plain -eq 0 ]] || df --block-size=1 --output=used,size -- "$home" 2>/dev/null | awk 'NR == 2 { printf "disk\t%s\t%s\n", $1, $2 }' || true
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
        remove "$id" "$before" || { result=failed; failed=1; }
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
