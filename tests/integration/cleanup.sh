#!/usr/bin/env bash
# Integration test of the cleanup (P7-001): scripts/cleanup.sh on a made-up
# home and system in a temporary folder, with stand-ins for pacman, paccache,
# journalctl, pgrep and sudo, and CleanupService. Nothing of the user is read
# or removed.

set -euo pipefail

TEST_NAME="cleanup"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
# Go's folder is read-only on purpose.
trap 'stop_shell; chmod -R u+w "$tmp"; cleanup' EXIT

export MAO_SHELL_CLEANUP_STUBS=1 MAO_SHELL_CLEANUP_ROOT="$tmp/cleanup" XDG_STATE_HOME="$tmp/state"
script="$repo_root/scripts/cleanup.sh"
home="$tmp/cleanup/home" var="$tmp/cleanup/var"
records="$tmp/state/mao-shell/cleanups.tsv"
mkdir -p "$tmp/bin" "$tmp/running"

stub() { printf '#!/usr/bin/env bash\n%s\n' "$2" >"$tmp/bin/$1"; chmod +x "$tmp/bin/$1"; }
# The last argument is the expression of names.
stub pgrep "for f in '$tmp/running/'*; do [[ \"\${f##*/}\" =~ ^(\${*: -1})\$ ]] && exit 0; done; exit 1"
stub sudo "echo sudo >>'$tmp/sudo'; exit 1"
stub paccache "case \$1 in
-dvvzk2) printf '%s\0' '$var/pkg/a-1.pkg.tar.zst' '==> finished' ;;
-dvvzuk0) printf '%s\0' '$var/pkg/a-1.pkg.tar.zst' '$var/pkg/b-1.pkg.tar.zst' ;;
-rk2) rm -f '$var/pkg/a-1.pkg.tar.zst' ;;
-ruk0) rm -f '$var/pkg/b-1.pkg.tar.zst' ;;
esac"
stub pacman "case \$1 in
-Qdtq) cat '$tmp/orphans' ;;
-Qi) printf 'Name : x\nInstalled Size  : 1.50 MiB\n' ;;
-Rns) echo \"\$*\" >'$tmp/removed'; : >'$tmp/orphans' ;;
esac"
stub journalctl "echo \"\$*\" >'$tmp/journal'"
export PATH="$tmp/bin:$PATH"

fill() { mkdir -p "$(dirname "$1")"; head -c "${2:-200000}" /dev/zero >"$1"; }
populate() {
    fill "$home/.cache/spotify/Data/00/song"
    fill "$home/.cache/spotify/Users/keep"
    fill "$home/.cache/BraveSoftware/x/y"
    fill "$home/.cache/thumbnails/large/a.png"
    fill "$home/.cache/go-build/ro/file"
    chmod a-w "$home/.cache/go-build/ro"
    fill "$home/.local/share/Trash/files/old"
    fill "$home/.local/share/Trash/info/old.trashinfo" 100
    fill "$home/Documents/mine"
    fill "$var/pkg/a-1.pkg.tar.zst" 1000
    fill "$var/pkg/b-1.pkg.tar.zst" 500
    fill "$var/lib/systemd/coredump/core.old"
    touch -d '10 days ago' "$var/lib/systemd/coredump/core.old"
    fill "$var/lib/systemd/coredump/core.new"
    printf 'lib\n' >"$tmp/orphans"
}
populate
# A link to elsewhere, inside a cache and in place of one.
ln -s "$home/Documents" "$home/.cache/thumbnails/link"
ln -s "$home/Documents" "$home/.cache/mozilla"
size_of() { "$script" --plain | awk -F'\t' -v id="$1" '$1 == id { print $5 }'; }

section "scan"
expect "what there is" "$("$script" --plain | cut -f1 | xargs)" "disk spotify brave thumbnails devtools crashes packages orphans trash"
expect "packages counted once" "$(size_of packages)" "1500"
expect "installed size" "$(size_of orphans)" "1572864"
check "nothing removed" test -e "$home/.cache/spotify/Data/00/song"
# As the user reads it.
# shellcheck disable=SC2088
expect "what a cache is" "$("$script" show spotify --plain | cut -f2)" "~/.cache/spotify/Data"
expect "what the trash has" "$("$script" show trash --plain | cut -f2)" "old"
expect "old packages, once" "$("$script" show packages --plain | xargs)" "1000 a-1.pkg.tar.zst 500 b-1.pkg.tar.zst"
expect "orphans with their size" "$("$script" show orphans --plain | xargs)" "1572864 x"
check "not another place" bash -c "! '$script' show /etc 2>/dev/null"

section "clean"
check "the real tools are never used on another tree" bash -c "! MAO_SHELL_CLEANUP_STUBS=0 '$script' clean --yes packages logs >/dev/null 2>&1 && [[ ! -e '$tmp/journal' && -e '$var/pkg/a-1.pkg.tar.zst' ]]"
check "an unknown name" bash -c "! '$script' clean --yes trash /etc 2>/dev/null"
check "no names" bash -c "! '$script' clean --yes 2>/dev/null"
check "without an answer" bash -c "! '$script' clean trash </dev/null 2>/dev/null"
check "with a no" bash -c "! echo n | '$script' clean trash 2>/dev/null"
"$script" clean --dry-run trash packages spotify >/dev/null 2>&1
check "nothing removed until then" bash -c "[[ -e '$home/.local/share/Trash/files/old' && -e '$var/pkg/a-1.pkg.tar.zst' && -e '$home/.cache/spotify/Data/00/song' && ! -e '$records' ]]"
touch "$tmp/running/spotify"
expect "in use" "$("$script" clean --plain --yes spotify)" "$(printf 'busy\tspotify\t0')"
check "left alone" test -e "$home/.cache/spotify/Data/00/song"
rm "$tmp/running/spotify"
before="$(size_of spotify)"
cleaned="$("$script" clean --plain --yes spotify)"
expect "measured" "$(tail -1 <<<"$cleaned")" "$(printf 'freed\tspotify\t%s' "$before")"
expect "told while it goes" "$(awk '$1 == "progress" { s += $3 } END { print s }' <<<"$cleaned")" "$before"
check "only its songs" bash -c "[[ -d '$home/.cache/spotify/Data' && ! -e '$home/.cache/spotify/Data/00' && -e '$home/.cache/spotify/Users/keep' ]]"
"$script" clean --yes thumbnails devtools firefox trash >/dev/null
check "read-only folders too" bash -c "[[ -z \"\$(ls -A '$home/.cache/go-build')\" ]]"
check "links are not followed" test -s "$home/Documents/mine"
check "the trash is empty" bash -c "[[ -z \"\$(ls -A '$home/.local/share/Trash/files' '$home/.local/share/Trash/info' | grep -v :)\" ]]"
"$script" clean --yes packages crashes orphans logs >/dev/null 2>&1
check "old packages" bash -c "[[ -z \"\$(ls -A '$var/pkg')\" ]]"
expect "only old crash dumps" "$(ls "$var/lib/systemd/coredump")" "core.new"
expect "pacman asks by itself" "$(cat "$tmp/removed")" "-Rns -- lib"
expect "logs of two weeks stay" "$(cat "$tmp/journal")" "--rotate --vacuum-time=2weeks"
expect "history" "$(cut -f2 "$records" | xargs)" "spotify thumbnails devtools trash packages crashes orphans"
check "never sudo here" test ! -e "$tmp/sudo"

section "large files"
# Empty inside: they take no space.
big() { mkdir -p "$(dirname "$1")"; truncate -s "$2" "$1"; }
big "$home/Videos/two words.mkv" 300M
big "$home/Videos/large" 200M
big "$home/.hidden/data.bin" 500M
big "$home/Videos/.git/pack" 500M
ln -s "$home/.hidden" "$home/way"
ln -s "$home/Videos/large" "$home/link"
expect "only files one can see, largest first" "$("$script" large --plain | tr '\0' '\n' | cut -f3 | sed "s|$home/||" | paste -sd,)" "Videos/two words.mkv,Videos/large"
refused() { ! "$script" discard --yes "$@" >/dev/null 2>&1; }
for path in "$home/Documents/mine" "$home/.hidden/data.bin" "$home/way/data.bin" "$home/link" "$home/Videos/../.hidden/data.bin" "$home/Videos" "/etc/passwd" "$home/none"; do
    check "refused: ${path#"$home"/}" refused "$home/Videos/large" "$path"
done
check "without an answer" bash -c "! '$script' discard '$home/Videos/large' </dev/null 2>/dev/null"
check "nothing moved until then" test -e "$home/Videos/large"
exec 7<"$home/Videos/large"
expect "in use" "$("$script" discard --plain --yes "$home/Videos/large" 2>/dev/null)" "$(printf 'busy\t209715200')"
exec 7<&-
expect "to the trash" "$("$script" discard --plain --yes -- "$home/Videos/large")" "$(printf 'moved\t209715200')"
check "there, to be restored" bash -c "[[ ! -e '$home/Videos/large' && -e '$home/.local/share/Trash/files/large' ]] && grep -q 'Videos/large' '$home/.local/share/Trash/info/large.trashinfo'"

section "the service"
populate
stub myterm "shift; \"\$@\" <<<y >'$tmp/terminal.out' 2>&1; echo done >>'$tmp/terminal.out'"
list() { ipc cleanup list | jq -r "$1"; }
list_is() { [[ "$(list "$1")" == "$2" ]]; }
start_shell TERMINAL="$tmp/bin/myterm" MAO_SHELL_DEV_MODULE=tests/modules/CleanupProbe.qml MAO_SHELL_DEV_MODULE_KIND=global
wait_for "nothing measured by itself" list_is .status idle
wait_for "history read" list_is '.history | length' 1
expect "scan" "$(ipc cleanup scan)" "ok"
wait_for "measured" list_is .status ready
expect "largest first" "$(list '[.items[].bytes] | . == (sort | reverse)')" "true"
check "the disk" bash -c "qs ipc --pid $qs_pid call cleanup list | jq -e '.disk.size > .disk.used'"
ipc cleanup contents trash >/dev/null
wait_for "what it contains" list_is '.contents.trash[0].name' old
expect "nothing chosen" "$(ipc cleanup clean "documents")" "cleanup.error.nothing"
# Headless there is no focused monitor: a panel gives the dialog its monitor.
ipc panels open dashboard TEST-1 >/dev/null
expect "asks" "$(ipc cleanup clean "spotify brave")" "asked"
check "names them" bash -c "qs ipc --pid $qs_pid call cleanupProbe dialog | grep -q Spotify.*Brave"
expect "only one at a time" "$(ipc cleanup clean trash)" "cleanup.error.busy"
expect "no" "$(ipc cleanupProbe answer false)" "ok"
check "nothing removed" test -e "$home/.cache/spotify/Data/00/song"
ipc cleanup clean "spotify brave" >/dev/null
ipc cleanupProbe answer true >/dev/null
wait_for "removed and measured again" list_is '(.freed > 0) and (.cleaning | not) and ([.items[].id] | contains(["spotify"]) | not)' true
expect "no error" "$(list .error)" ""
wait_for "terminal found" bash -c "qs ipc --pid $qs_pid call applications status | grep -q myterm"
populate
ipc cleanup scan >/dev/null
wait_for "measured once more" list_is '[.items[].id] | contains(["spotify"])' true
ipc panels open cleanup TEST-1 >/dev/null
ipc cleanup clean spotify >/dev/null
expect "its own panel stays under the question" "$(ipc panels status | jq -c '[.name, .dialog > 0]')" '["cleanup",true]'
ipc cleanupProbe answer false >/dev/null
expect "the system's in a terminal" "$(ipc cleanup clean packages)" "asked"
wait_for "removed there" grep -q "packages: freed" "$tmp/terminal.out"
wait_for "and noticed" list_is '[.items[].id] | contains(["packages"]) | not' true

expect "large files" "$(ipc cleanup large)" "ok"
wait_for "found" list_is '.large | map(.name) | join(",")' "two words.mkv"
expect "one that is not there" "$(ipc cleanup discard "$home/Documents/mine")" "cleanup.error.nothing"
ipc panels open cleanup TEST-1 >/dev/null
expect "asks" "$(ipc cleanup discard "$home/Videos/two words.mkv")" "asked"
check "still there" test -e "$home/Videos/two words.mkv"
ipc cleanupProbe answer true >/dev/null
wait_for "moved" list_is '[.discarded.moved, (.large | length), .error] | join(",")' "1,0,"
check "in the trash" test -e "$home/.local/share/Trash/files/two words.mkv"
check "names are not logged" bash -c "! grep -q 'two words' '$log'"

finish
