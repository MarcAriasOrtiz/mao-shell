#!/usr/bin/env bash
# Integration test for services/wallpaper/WallpaperService.qml (P4-018),
# headless, on a temporary folder of images, with a fake awww and a fake
# palette script, so the user's wallpaper and colours never change.
#
# - recursive scan, one entry for an image and a link to it, search;
# - thumbnails made and kept; an invalid image is left out and not retried;
#   a changed original gets a new thumbnail and the old one is deleted;
# - apply: awww gets the path as one argument, for every monitor (no -o), the
#   path file is written, the palette script runs and the theme follows;
# - random: among the matches of a search, never the current one;
# - hostile file names stay data; missing and unset folders are reported.
#
# Single-quoted $(...) below is meant literally: it is a hostile file name.
# shellcheck disable=SC2016

set -euo pipefail

TEST_NAME="wallpaper-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

command -v magick >/dev/null || { echo "wallpaper-service: ImageMagick not installed, skipped"; exit 0; }
command -v vipsthumbnail >/dev/null || command -v magick >/dev/null || { echo "wallpaper-service: no thumbnailer, skipped"; exit 0; }

walls="$tmp/walls" bin="$tmp/bin" thumbs="$tmp/cache/mao-shell/wallpapers"
calls="$tmp/awww-calls" pathfile="$tmp/current-path" ran="$tmp/palette-ran"
mkdir -p "$walls/nature/deep" "$walls/anime" "$bin"
magick -size 64x40 xc:'#336699' "$walls/nature/Montaña 2.png"
magick -size 64x40 xc:'#993366' "$walls/nature/deep/Montaña 10.jpg"
magick -size 40x64 xc:'#669933' "$walls/anime/city.webp"
magick -size 64x40 xc:'#123456' "$walls/anime/\$(touch PWNED) x.png"
ln -s "$walls/anime/city.webp" "$walls/link-to-city.webp"
printf 'not an image' >"$walls/broken.png"
printf 'notes' >"$walls/readme.txt"

# Fake awww: records each call (one argument per line) and answers query.
cat >"$bin/awww" <<EOF
#!/bin/sh
if [ "\$1" = query ]; then
    echo ": HEADLESS-1: 1920x1080, scale: 1, currently displaying: image: \$(cat "$tmp/shown" 2>/dev/null)"
    exit 0
fi
printf '%s\n' "\$@" >>"$calls"
printf '%s\n' "--" >>"$calls"
for last; do :; done
printf '%s' "\$last" >"$tmp/shown"
EOF
# Fake palette script: reads the path file, as the user's script does, and
# writes a Wallust-template palette for ThemeService.
cat >"$tmp/palette.sh" <<EOF
#!/bin/sh
cat "$pathfile" >"$ran"
mkdir -p "$(dirname "$palette")"
jq -n '{source: "wallust", background: "#202830", foreground: "#E9E3D9",
    color0: "#464747", color1: "#4C473F", color2: "#524A44", color3: "#88475A",
    color4: "#7A6F5F", color5: "#627D6B", color6: "#90836F", color7: "#D7CEC1",
    color8: "#979087", color9: "#665F54", color10: "#6D635B", color11: "#B55F78",
    color12: "#A2947E", color13: "#82A78F", color14: "#C1AF93", color15: "#D7CEC1"}' >"$palette.tmp"
mv "$palette.tmp" "$palette"
EOF
chmod +x "$bin/awww" "$tmp/palette.sh"

mkdir -p "$(dirname "$cfg")"
jq -n --arg d "$walls" '{ version: 1, wallpaper: { directory: $d } }' >"$cfg"

start_shell PATH="$bin:$PATH" MAO_SHELL_WALLPAPER_SCRIPT="$tmp/palette.sh" MAO_SHELL_WALLPAPER_PATH_FILE="$pathfile"
st() { ipc wallpaper status | jq -r "$1"; }
wait_for "ready" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status 2>/dev/null | jq -r .status) == ready ]]"

section "scan"
expect "refresh" "$(ipc wallpaper refresh)" "ok"
wait_for "scanned" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .scan) == ready ]]"
wait_for "thumbnails made" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .pending) == 0 ]]"
expect "images once each, broken left out, natural order" "$(ipc wallpaper images '' | jq -c .)" \
    '["anime/$(touch PWNED) x.png","anime/city.webp","nature/deep/Montaña 10.jpg","nature/Montaña 2.png"]'
expect "search by folder and accents" "$(ipc wallpaper images 'NATURE montana 2' | jq -c .)" '["nature/Montaña 2.png"]'
expect "thumbnails" "$(find "$thumbs" -name '*.jpg' | wc -l)" "4"
expect "invalid image marked" "$(find "$thumbs" -name '*.bad' | wc -l)" "1"
expect "thumbnails private" "$(stat -c %a "$(find "$thumbs" -name '*.jpg' -print -quit)")" "600"
check "nothing ran" test ! -e "$tmp/PWNED" -a ! -e PWNED

section "cache"
before="$(find "$thumbs" -name '*.jpg' -printf '%f %T@\n' | sort)"
expect "refresh again" "$(ipc wallpaper refresh)" "ok"
wait_for "scanned again" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .scan) == ready ]]"
sleep 0.5
expect "thumbnails reused, invalid not retried" "$(find "$thumbs" -name '*.jpg' -printf '%f %T@\n' | sort)" "$before"
magick -size 80x50 xc:'#aa0000' "$walls/nature/Montaña 2.png"
rm "$walls/anime/city.webp" "$walls/link-to-city.webp"
expect "refresh after changes" "$(ipc wallpaper refresh)" "ok"
# broken.png is still listed by the scan; filter() leaves it out.
wait_for "rescanned" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r '.scan + \" \" + (.images|tostring) + \" \" + (.pending|tostring)') == 'ready 4 0' ]]"
wait_for "changed one regenerated, removed one deleted" bash -c "[[ \$(find '$thumbs' -name '*.jpg' | wc -l) == 3 ]]"

section "apply"
target="$walls/nature/Montaña 2.png"
expect "unknown path refused" "$(ipc wallpaper apply /etc/passwd)" "wallpaper.error.notFound"
expect "invalid image refused" "$(ipc wallpaper apply "$walls/broken.png")" "wallpaper.error.notFound"
expect "apply" "$(ipc wallpaper apply "$target")" "ok"
wait_for "palette script ran" test -s "$ran"
wait_for "applied" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .applying) == false ]]"
expect "awww arguments: every monitor, path as one argument" "$(tr '\n' '|' <"$calls")" \
    "img|--transition-type|any|--transition-duration|2|--transition-fps|60|--transition-bezier|.43,1.19,1,.4|$target|--|"
expect "path file" "$(cat "$pathfile")" "$target"
expect "script read it" "$(cat "$ran")" "$target"
expect "no error" "$(st .error)" ""
expect "current" "$(st .current)" "$target"
wait_for "theme follows the palette" bash -c "[[ \$(qs ipc --pid $qs_pid call theme status) == 'ready (palette: wallust)' ]]"
hostile="$walls/anime/\$(touch PWNED) x.png"
expect "hostile name" "$(ipc wallpaper apply "$hostile")" "ok"
wait_for "applied as data" bash -c "[[ \$(cat '$pathfile') == '$hostile' ]]"
check "still nothing ran" test ! -e "$tmp/PWNED" -a ! -e PWNED -a ! -e "$walls/anime/PWNED"
wait_for "idle" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .applying) == false ]]"
expect "random among the matches" "$(ipc wallpaper random 'montana 10')" "ok"
wait_for "random applied" bash -c "[[ \$(cat '$pathfile') == '$walls/nature/deep/Montaña 10.jpg' ]]"
wait_for "idle again" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .applying) == false ]]"
expect "random with no match" "$(ipc wallpaper random 'zzz')" "wallpaper.error.notFound"
expect "random, any" "$(ipc wallpaper random '')" "ok"
wait_for "another one than the current" bash -c "[[ \$(cat '$pathfile') != '$walls/nature/deep/Montaña 10.jpg' ]]"
stop_shell

section "folders"
jq -n --arg d "$tmp/nowhere" '{ version: 1, wallpaper: { directory: $d } }' >"$cfg"
start_shell PATH="$bin:$PATH" MAO_SHELL_WALLPAPER_SCRIPT="$tmp/palette.sh" MAO_SHELL_WALLPAPER_PATH_FILE="$pathfile"
wait_for "started" bash -c "qs ipc --pid $qs_pid call wallpaper status"
ipc wallpaper refresh >/dev/null
wait_for "missing folder" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .scan) == missing ]]"
check "thumbnails kept" test "$(find "$thumbs" -name '*.jpg' | wc -l)" -eq 3
stop_shell
jq -n '{ version: 1, wallpaper: { directory: "" } }' >"$cfg"
start_shell PATH="$bin:$PATH"
wait_for "started" bash -c "qs ipc --pid $qs_pid call wallpaper status"
expect "no folder" "$(ipc wallpaper refresh)" "unset"

section "without awww"
stop_shell
bare="$tmp/bare"
mkdir -p "$bare"
for tool in qs sh; do ln -s "$(command -v "$tool")" "$bare/$tool"; done
jq -n --arg d "$walls" '{ version: 1, wallpaper: { directory: $d } }' >"$cfg"
start_shell PATH="$bare"
wait_for "unavailable" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status 2>/dev/null | jq -r .status) == unavailable ]]"
expect "apply refused" "$(ipc wallpaper apply "$target")" "wallpaper.error.unavailable"

finish
