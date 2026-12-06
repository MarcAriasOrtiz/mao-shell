#!/usr/bin/env bash
# Integration test for services/files/RecentFileService.qml and
# TrashService.qml (P4-025), headless, on a temporary home, data directory
# and trash, so the user's recent files and trash are never read or changed.
#
# - recent files: recently-used.xbel parsed, newest first, files that no
#   longer exist and non-local entries left out, hostile names kept as data;
# - trash: listed newest first, original paths decoded, broken items left
#   out; restore puts an item back (creating its folder), never over an
#   existing file, and updates info/ and directorysizes;
# - deleting asks first: headless there is no confirmation, so nothing is
#   deleted; the delete and empty scripts are then run directly and stay
#   inside the trash (names with "/" or ".." are refused).
#
# Single-quoted $(...) below is meant literally: it is a hostile file name.
# shellcheck disable=SC2016

set -euo pipefail

TEST_NAME="files-trash"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

home="$tmp/home" data="$tmp/data"
trash="$data/Trash"
hostile='$(touch PWNED) nota.txt'
mkdir -p "$home/Documentos" "$trash/files" "$trash/info"

# --- Recent files -------------------------------------------------------------
echo informe >"$home/Documentos/informe final.pdf"
echo notas >"$home/notas.txt"
echo x >"$home/$hostile"
cat >"$data/recently-used.xbel" <<XBEL
<?xml version="1.0" encoding="UTF-8"?>
<xbel version="1.0">
  <bookmark href="file://$home/Documentos/informe%20final.pdf" added="2026-12-01T10:00:00Z" modified="2026-12-01T10:00:00Z" visited="2026-12-03T09:00:00Z"/>
  <bookmark href="file://$home/notas.txt" added="2026-12-02T10:00:00Z" modified="2026-12-04T10:00:00Z" visited="2026-12-02T10:00:00Z"/>
  <bookmark href="file://$home/borrado.txt" added="2026-12-05T10:00:00Z" modified="2026-12-05T10:00:00Z" visited="2026-12-05T10:00:00Z"/>
  <bookmark href="https://example.com/x" added="2026-12-05T10:00:00Z" modified="2026-12-05T10:00:00Z" visited="2026-12-05T10:00:00Z"/>
  <bookmark href="file://$home/%24(touch%20PWNED)%20nota.txt" added="2026-11-30T10:00:00Z" modified="2026-11-30T10:00:00Z" visited="2026-11-30T10:00:00Z"/>
</xbel>
XBEL

# --- Trash ------------------------------------------------------------------------
# trashed <name> <encoded original path> <date> [dir]
trashed() {
    if [[ "${4:-}" == dir ]]; then mkdir -p "$trash/files/$1/sub"; echo y >"$trash/files/$1/sub/b"; else echo "$1" >"$trash/files/$1"; fi
    printf '[Trash Info]\nPath=%s\nDeletionDate=%s\n' "$2" "$3" >"$trash/info/$1.trashinfo"
}
trashed "viejo.txt" "$home/viejo.txt" "2026-11-01T10:00:00"
trashed "Mis fotos" "$home/Imágenes/Mis%20fotos" "2026-12-01T10:00:00" dir
trashed "$hostile" "$home/borrador/%24(touch%20PWNED)%20nota.txt" "2026-12-02T10:00:00"
trashed "notas.txt" "$home/notas.txt" "2026-11-15T10:00:00"
trashed "sin-ruta.txt" "relativo/sin-ruta.txt" "2026-11-20T10:00:00"
# An info without its file, and a file without its info: left out.
printf '[Trash Info]\nPath=/x\nDeletionDate=2026-12-03T10:00:00\n' >"$trash/info/huerfano.trashinfo"
echo z >"$trash/files/sin-info"
printf '4096 1764000000000 Mis%%20fotos\n10 1764000000000 otra\n' >"$trash/directorysizes"
# Outside the trash: must survive everything.
echo keep >"$data/keep.txt"
echo keep >"$tmp/x"

mkdir -p "$(dirname "$cfg")"
echo '{ "version": 1 }' >"$cfg"
start_shell HOME="$home" XDG_DATA_HOME="$data"
wait_for "started" bash -c "qs ipc --pid $qs_pid call trash list >/dev/null 2>&1"

section "recent files"
ipc recent refresh >/dev/null
wait_for "recent read" bash -c "[[ \$(qs ipc --pid $qs_pid call recent list | jq -r .status) == ready ]]"
expect "newest first, gone and remote ones left out" "$(ipc recent list | jq -c '[.files[].name]')" "[\"notas.txt\",\"informe final.pdf\",\"$hostile\"]"
# shellcheck disable=SC2088 # a literal "~", as the service shows it
expect "folder shown with ~" "$(ipc recent list | jq -r '.files[1].dir')" "~/Documentos"
expect "only listed files open" "$(ipc recent open /etc/passwd)" "files.error.notFound"

section "trash list"
ipc trash refresh >/dev/null
wait_for "trash read" bash -c "[[ \$(qs ipc --pid $qs_pid call trash list | jq -r .status) == ready ]]"
expect "newest first, broken items left out" "$(ipc trash list | jq -c '[.items[].name]')" \
    "[\"$hostile\",\"Mis fotos\",\"sin-ruta.txt\",\"notas.txt\",\"viejo.txt\"]"
expect "original path decoded" "$(ipc trash list | jq -r '.items[1].path')" "$home/Imágenes/Mis fotos"
expect "folders marked" "$(ipc trash list | jq -r '.items[1].dir')" "true"
expect "relative path unusable" "$(ipc trash list | jq -r '.items[2].path')" ""

section "restore"
expect "restore a folder" "$(ipc trash restore 'Mis fotos')" "ok"
wait_for "restored" test -f "$home/Imágenes/Mis fotos/sub/b"
check "info removed" test ! -e "$trash/info/Mis fotos.trashinfo"
check "file gone from the trash" test ! -e "$trash/files/Mis fotos"
wait_for "directorysizes updated" bash -c "[[ \$(cat '$trash/directorysizes') == '10 1764000000000 otra' ]]"
expect "restore a hostile name into a new folder" "$(ipc trash restore "$hostile")" "ok"
wait_for "restored as data" test -f "$home/borrador/$hostile"
check "nothing ran" test ! -e PWNED -a ! -e "$home/PWNED" -a ! -e "$tmp/PWNED"
wait_for "list updated" bash -c "[[ \$(qs ipc --pid $qs_pid call trash list | jq '.items | length') == 3 ]]"
expect "never over an existing file" "$(ipc trash restore notas.txt)" "ok"
wait_for "refused" bash -c "[[ \$(qs ipc --pid $qs_pid call trash list | jq -r .error) == files.trash.error.exists ]]"
expect "existing file kept" "$(cat "$home/notas.txt")" "notas"
check "item kept in the trash" test -f "$trash/files/notas.txt" -a -f "$trash/info/notas.txt.trashinfo"
expect "no original path" "$(ipc trash restore sin-ruta.txt)" "files.trash.error.noPath"
expect "unknown name" "$(ipc trash restore ../x)" "files.trash.error.notFound"

section "delete asks first"
expect "headless: no confirmation, nothing deleted" "$(ipc trash remove viejo.txt)" "files.trash.error.confirm"
expect "empty asks too" "$(ipc trash empty)" "files.trash.error.confirm"
check "still there" test -f "$trash/files/viejo.txt"
stop_shell

section "delete and empty scripts"
# The scripts as the service runs them, read from trashLogic.js.
js_const() {
    python3 - "$repo_root/services/files/trashLogic.js" "$1" <<'PY'
import re, sys
src = open(sys.argv[1]).read()
consts = {}
for name, expr in re.findall(r"^const (\w+) = (.*?);\s*$", src, re.S | re.M):
    if not re.fullmatch(r"(\s*([A-Za-z_]\w*|'(?:[^'\\]|\\.)*')\s*\+?)+", expr):
        continue
    parts = re.findall(r"[A-Za-z_]\w*|'(?:[^'\\]|\\.)*'", expr)
    out = ""
    for p in parts:
        out += consts[p] if p[0] != "'" else p[1:-1].encode().decode("unicode_escape").encode("latin-1").decode()
    consts[name] = out
print(consts[sys.argv[2]], end="")
PY
}
delete_script="$(js_const DELETE_SCRIPT)"
empty_script="$(js_const EMPTY_SCRIPT)"
check "scripts read" test -n "$delete_script" -a -n "$empty_script"
set +e
sh -c "$delete_script" sh "$trash" "../keep.txt" "x" ""; rc=$?
set -e
expect "a name with .. refused" "$rc" "5"
set +e
sh -c "$delete_script" sh "$data" "keep.txt" "x" ""; rc=$?
set -e
expect "a directory that is not a trash refused" "$rc" "5"
sh -c "$delete_script" sh "$trash" "viejo.txt" "viejo.txt" ""
check "deleted" test ! -e "$trash/files/viejo.txt" -a ! -e "$trash/info/viejo.txt.trashinfo"
sh -c "$empty_script" sh "$trash"
expect "emptied" "$(find "$trash/files" "$trash/info" -mindepth 1 | wc -l)" "0"
check "no directorysizes left" test ! -e "$trash/directorysizes"
check "outside the trash untouched" test -f "$data/keep.txt" -a -f "$tmp/x" -a -f "$data/recently-used.xbel"
check "restored files untouched" test -f "$home/Imágenes/Mis fotos/sub/b" -a -f "$home/notas.txt"

finish
