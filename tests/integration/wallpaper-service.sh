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
# - palettes: made ahead of time with a fake Wallust (the user's settings,
#   only the mao-shell template, the cache given), kept and pruned; colour
#   families; the theme takes the palette as soon as awww shows the image;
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
sleep 3
cat "$pathfile" >"$ran"
echo run >>"$tmp/script-runs"
mkdir -p "$(dirname "$palette")"
jq -n '{source: "wallust", background: "#202830", foreground: "#E9E3D9",
    color0: "#464747", color1: "#4C473F", color2: "#524A44", color3: "#88475A",
    color4: "#7A6F5F", color5: "#627D6B", color6: "#90836F", color7: "#D7CEC1",
    color8: "#979087", color9: "#665F54", color10: "#6D635B", color11: "#B55F78",
    color12: "#A2947E", color13: "#82A78F", color14: "#C1AF93", color15: "#D7CEC1"}' >"$palette.tmp"
mv "$palette.tmp" "$palette"
EOF
# Fake Wallust: `wallust -d <dir> run ... <image>`. Records its configuration
# and cache, then writes the template's target: blue accents for the
# mountains, red for the rest; fails for the city and the broken image.
cat >"$bin/wallust" <<'EOF'
#!/bin/sh
# Applying (`cs <file>`, or `run -s [-p mode] <image>` without a kept file):
# recorded, the colours left alone.
# `cs` writes the kept palette through the mao-shell template, as Wallust does.
# A configuration directory given for applying (nested sessions) is recorded.
if [ "$1" = -d ] && [ "$3" = cs ]; then
    printf '%s\n' "$2" >>"$WALLUST_LOG.dirs"
    shift 2
fi
case "$1" in
cs | run) printf '%s\n' "$*" >>"$WALLUST_LOG.applied"
    for last; do :; done
    if [ "$1 $2 $3" = "cs -f pywal" ]; then
        jq '.special + .colors | del(.cursor)' "$last" >"$XDG_CACHE_HOME/mao-shell/wallust.json"
    elif [ "$1" = cs ] && [ -s "${last%.wallust}.json" ]; then
        cp "${last%.wallust}.json" "$XDG_CACHE_HOME/mao-shell/wallust.json"
    fi
    exit 0 ;;
esac
dir=$2
for last; do :; done
img=$(readlink "$last")
printf '%s\n' "$XDG_CACHE_HOME" >>"$WALLUST_LOG"
mode=""; prev=""; for a; do [ "$prev" = -p ] && mode=$a; prev=$a; done
printf '%s\n' "${mode:-user}" >>"$WALLUST_LOG.modes"
cp "$dir/wallust.toml" "$WALLUST_LOG.toml.$$" && mv -f "$WALLUST_LOG.toml.$$" "$WALLUST_LOG.toml"
case "$img" in *city* | *broken*) exit 1 ;; *Montaña*) a='#3060C0' ;; *) a='#D02020' ;; esac
# The soft variant in green, to tell it apart.
[ "$mode" = softdark16 ] && a='#20A040'
# Wallust's cache: a large backend file and the small final palette.
mkdir -p "$XDG_CACHE_HOME/wallust/k_1.7"
head -c 100000 /dev/zero >"$XDG_CACHE_HOME/wallust/k_1.7/Kmeans"
printf '{"color1":"%s"}' "$a" >"$XDG_CACHE_HOME/wallust/k_1.7/Kmeans_LabMixed_11_Dark16"
target=$(sed -n 's/^mao-shell.target = "\(.*\)"$/\1/p' "$dir/wallust.toml")
sed -e "s/{{background}}/#101010/; s/{{foreground}}/#EEEEEE/; s/{{color0}}/#101010/; s/{{color7}}/#CCCCCC/; s/{{color8}}/#808080/; s/{{color15}}/#CCCCCC/" \
    -e "s/{{color[0-9]*}}/$a/" "$dir/templates/mao-shell.json" >"$target"
EOF
chmod +x "$bin/awww" "$tmp/palette.sh" "$bin/wallust"
# The user's Wallust settings: kept, but not their templates.
mkdir -p "$tmp/wallust"
printf 'backend = "kmeans"\npalette = "dark16"\n\n[templates]\nuser.template = "x"\nuser.target = "/nowhere"\n' >"$tmp/wallust/wallust.toml"

mkdir -p "$(dirname "$cfg")"
jq -n --arg d "$walls" '{ version: 1, wallpaper: { directory: $d } }' >"$cfg"

start_shell PATH="$bin:$PATH" MAO_SHELL_WALLPAPER_SCRIPT="$tmp/palette.sh" MAO_SHELL_WALLPAPER_PATH_FILE="$pathfile" \
    WALLUST_LOG="$tmp/wallust-log"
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

section "palettes"
wait_for "palettes made" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r '(.palettes|tostring) + \" \" + (.palettesPending|tostring)') == '3 0' ]]"
expect "palettes status" "$(st .palettesStatus)" "ready"
expect "kept as files" "$(find "$thumbs" -maxdepth 1 -name '*.json' | wc -l)" "3"
expect "palettes private" "$(stat -c %a "$(find "$thumbs" -maxdepth 1 -name '*.json' -print -quit)")" "600"
expect "failures marked" "$(find "$thumbs" -maxdepth 1 -name '*.pbad' | wc -l)" "2"
check "a temporary Wallust cache" bash -c "sort -u '$tmp/wallust-log' | grep -q '^$thumbs/.wallust-[0-9]*/cache\$'"
expect "Wallust's palette kept" "$(find "$thumbs" -maxdepth 1 -name '*.wallust' | wc -l)" "3"
expect "Wallust's palette is the small one" "$(cat "$(find "$thumbs" -maxdepth 1 -name '*.wallust' -print -quit)" | head -c 10)" '{"color1":'
check "the user's settings" grep -qx 'backend = "kmeans"' "$tmp/wallust-log.toml"
check "not the user's templates" bash -c "! grep -q nowhere '$tmp/wallust-log.toml'"
check "only the mao-shell template" grep -q '^mao-shell.template = "mao-shell.json"' "$tmp/wallust-log.toml"
expect "colour families" "$(st '.tones|join(",")')" "red,blue"
expect "blue ones" "$(ipc wallpaper tone blue | jq -c .)" '["nature/deep/Montaña 10.jpg","nature/Montaña 2.png"]'
expect "red ones" "$(ipc wallpaper tone red | jq -c .)" '["anime/$(touch PWNED) x.png"]'
expect "palette of an image" "$(ipc wallpaper palette "$walls/nature/Montaña 2.png" | jq -r .color1)" "#3060C0"
check "no Wallust cache of the shell's own" test ! -e "$thumbs/.wallust-cache"
check "no configuration left" bash -c "! ls -d '$thumbs'/.wallust-* 2>/dev/null"

section "variants of every image (P5-014)"
variants="$thumbs/variants"
# Three images with a palette, five variants each (Normal is the palette).
wait_for "variants made" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r '(.variants|tostring) + \" \" + (.variantsPending|tostring)') == '15 0' ]]"
expect "kept as files" "$(find "$variants" -name '*.json' | wc -l) $(find "$variants" -name '*.wallust' | wc -l)" "15 15"
expect "variants private" "$(stat -c %a "$(find "$variants" -name '*.json' -print -quit)")" "600"
check "each Wallust mode asked" bash -c "for m in user darkcomp16 harddark16 softdark16 saliencedarkbalanced16 light16; do grep -qx \$m '$tmp/wallust-log.modes' || exit 1; done"
check "Wallust's cache not kept" bash -c "! find '$tmp' -name Kmeans 2>/dev/null | grep -q ."
check "no configuration left in variants" bash -c "! ls -d '$variants'/.wallust-* 2>/dev/null"
expect "no variants for images without a palette" "$(find "$variants" -name '*.pbad' | wc -l)" "0"
calls_before=$(wc -l <"$tmp/wallust-log")

section "cache"
before="$(find "$thumbs" -name '*.jpg' -printf '%f %T@\n' | sort)"
expect "refresh again" "$(ipc wallpaper refresh)" "ok"
wait_for "scanned again" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .scan) == ready ]]"
sleep 0.5
expect "thumbnails reused, invalid not retried" "$(find "$thumbs" -name '*.jpg' -printf '%f %T@\n' | sort)" "$before"
# Leftovers of another folder: more files than one command line takes.
for i in $(seq 1 70); do : >"$thumbs/2049-1234567-12345678-1796539262_90190617$i.jpg"; : >"$thumbs/2049-1234567-12345678-1796539262_90190617$i.json"; done
: >"$variants/2049-1-2-3.soft.json"; : >"$variants/2049-1-2-3.soft.wallust"; : >"$variants/2049-1-2-4.light.pbad"
magick -size 80x50 xc:'#aa0000' "$walls/nature/Montaña 2.png"
rm "$walls/anime/city.webp" "$walls/link-to-city.webp"
expect "refresh after changes" "$(ipc wallpaper refresh)" "ok"
# broken.png is still listed by the scan; filter() leaves it out.
wait_for "rescanned" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r '.scan + \" \" + (.images|tostring) + \" \" + (.pending|tostring)') == 'ready 4 0' ]]"
wait_for "140 leftovers deleted" bash -c "[[ \$(find '$thumbs' -name '2049-1234567-*' | wc -l) == 0 ]]"
wait_for "leftover variants deleted" bash -c "[[ \$(find '$variants' -name '2049-*' | wc -l) == 0 ]]"
wait_for "changed one regenerated, removed one deleted" bash -c "[[ \$(find '$thumbs' -name '*.jpg' | wc -l) == 3 ]]"
wait_for "palettes: changed one made again, removed ones deleted" bash -c "[[ \$(find '$thumbs' -maxdepth 1 -name '*.json' | wc -l) == 3 && \$(find '$thumbs' -maxdepth 1 -name '*.pbad' | wc -l) == 1 ]]"
wait_for "variants: changed one made again, old ones deleted" bash -c "[[ \$(find '$variants' -name '*.json' | wc -l) == 15 && \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .variantsPending) == 0 ]]"
expect "only the changed image went to Wallust (palette and five variants)" "$(( $(wc -l <"$tmp/wallust-log") - calls_before ))" "6"

section "apply"
target="$walls/nature/Montaña 2.png"
expect "unknown path refused" "$(ipc wallpaper apply /etc/passwd)" "wallpaper.error.notFound"
expect "invalid image refused" "$(ipc wallpaper apply "$walls/broken.png")" "wallpaper.error.notFound"
expect "theme before" "$(ipc theme status)" "ready (palette: fallback)"
expect "apply" "$(ipc wallpaper apply "$target")" "ok"
# The palette script waits before writing: the theme follows before it.
wait_for "theme takes the palette at once" bash -c "[[ \$(qs ipc --pid $qs_pid call theme status) == 'ready (palette: wallust)' ]]"
check "before the palette file" test ! -e "$palette"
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
wait_for "idle once more" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .applying) == false ]]"

section "variants of the current wallpaper"
pal() { ipc palettes status | jq -r "$1"; }
calls_before=$(wc -l <"$tmp/wallust-log")
expect "apply for variants" "$(ipc wallpaper apply "$target")" "ok"
wait_for "its variants listed" bash -c "[[ \$(qs ipc --pid $qs_pid call palettes status | jq -r '.status + \" \" + ([.variants[] | select(. != null)] | length | tostring)') == 'ready 6' ]]"
key="$(pal .key)"
expect "Normal is its palette" "$(pal .variants.normal.color1)" "$(ipc wallpaper palette "$target" | jq -r .color1)"
expect "read from the kept files" "$(pal .variants.soft.color1)" "$(jq -r .color1 "$variants/$key.soft.json")"
wait_for "idle before another" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .applying) == false ]]"
expect "apply another" "$(ipc wallpaper apply "$walls/nature/deep/Montaña 10.jpg")" "ok"
wait_for "the other's variants listed" bash -c "[[ \$(qs ipc --pid $qs_pid call palettes status | jq -r '(.key != \"$key\" and .status == \"ready\" and ([.variants[] | select(. != null)] | length) == 6) | tostring') == true ]]"
expect "the first one's kept" "$(find "$variants" -name "$key.*.json" | wc -l)" "5"
expect "nothing made again" "$(( $(wc -l <"$tmp/wallust-log") - calls_before ))" "0"
wait_for "idle after variants" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .applying) == false ]]"

section "palette style (P5-014)"
key="$(pal .key)"
tc() { ipc theme targetColor primary; }
wait_for "theme on the wallpaper's palette" bash -c "[[ \$(qs ipc --pid $qs_pid call palettes status | jq -r .variants.soft.color12) == '#20A040' ]]"
normal_primary="$(tc)"
expect "default style" "$(pal .style)" ""
expect "preview" "$(ipc palettes preview soft)" "ok"
soft_primary="$(tc)"
check "previewed colours differ" test "$soft_primary" != "$normal_primary"
expect "previewing" "$(pal .previewing)" "true"
expect "cancel" "$(ipc palettes cancel)" "ok"
expect "back to the palette in use" "$(tc)" "$normal_primary"
expect "a preview applied nothing" "$(cat "$tmp/wallust-log.applied" 2>/dev/null | wc -l)" "0"
expect "unknown style" "$(ipc palettes choose bogus)" "palettes.error.unknown"
runs_before=$(wc -l <"$tmp/script-runs")
expect "choose soft" "$(ipc palettes choose soft)" "ok"
expect "theme at once" "$(tc)" "$soft_primary"
wait_for "applied with Wallust" bash -c "[[ \$(tail -n 1 '$tmp/wallust-log.applied' 2>/dev/null) == 'cs -f wallust -s -q $variants/$key.soft.wallust' ]]"
wait_for "idle after choosing" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .applying) == false ]]"
expect "the palette script not run to choose" "$(wc -l <"$tmp/script-runs")" "$runs_before"
expect "saved" "$(st .style) $(pal .style)" "soft soft"
wait_for "written to the configuration" bash -c "[[ \$(jq -r .palette.style '$cfg') == soft ]]"
# A wallpaper change keeps the style: script first, then the variant.
other="$target"
expect "apply with a style" "$(ipc wallpaper apply "$other")" "ok"
# The script writes the user's palette after 3 s; the variant stays on screen.
sleep 4
expect "variant kept on screen during the script" "$(tc)" "$soft_primary"
wait_for "idle after applying with a style" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .applying) == false ]]"
expect "script ran" "$(wc -l <"$tmp/script-runs")" "$((runs_before + 1))"
check "then its soft variant" bash -c "tail -n 1 '$tmp/wallust-log.applied' | grep -q '^cs -f wallust -s -q $variants/.*\.soft\.wallust\$'"
check "not the first wallpaper's" bash -c "! tail -n 1 '$tmp/wallust-log.applied' | grep -q '$key'"
wait_for "theme on the other's soft variant" bash -c "[[ \$(qs ipc --pid $qs_pid call theme targetColor primary) == '$soft_primary' ]]"
expect "choose normal" "$(ipc palettes choose normal)" "ok"
wait_for "idle after normal" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .applying) == false ]]"
expect "normal runs the user's script again" "$(wc -l <"$tmp/script-runs")" "$((runs_before + 2))"
expect "normal saved as the default" "$(pal .style)" ""

section "custom palettes (P5-014)"
expect "none at first" "$(ipc palettes customs)" "[]"
expect "a name is needed" "$(ipc palettes create soft '  ')" "palettes.error.name"
expect "from a variant" "$(ipc palettes create soft 'My green')" "custom-1"
expect "duplicated" "$(ipc palettes create custom-1 'Copy')" "custom-2"
expect "listed" "$(ipc palettes customs | jq -c '[.[] | [.id, .name, .color12]]')" '[["custom-1","My green","#20A040"],["custom-2","Copy","#20A040"]]'
expect "renamed" "$(ipc palettes rename custom-2 'Orange')" "ok"
expect "low contrast refused" "$(ipc palettes edit custom-2 '{"foreground":"#202020"}' | cut -d' ' -f1)" "palettes.error.contrast"
expect "nothing saved then" "$(ipc palettes customs | jq -r '.[1].foreground')" "#EEEEEE"
expect "edited" "$(ipc palettes edit custom-2 '{"color12":"#E08030","color9":"#E08030"}')" "ok"
wait_for "saved to the configuration" bash -c "[[ \$(jq -c '[.palette.custom[] | .name]' '$cfg') == '[\"My green\",\"Orange\"]' ]]"
expect "preview a custom one" "$(ipc palettes preview custom-2)" "ok"
orange_primary="$(tc)"
check "its colours shown" test "$orange_primary" != "$normal_primary" -a "$orange_primary" != "$soft_primary"
expect "cancel" "$(ipc palettes cancel)" "ok"
runs_before=$(wc -l <"$tmp/script-runs")
expect "choose it" "$(ipc palettes choose custom-2)" "ok"
expect "theme at once" "$(tc)" "$orange_primary"
wait_for "applied as a pywal file" bash -c "[[ \$(tail -n 1 '$tmp/wallust-log.applied') == 'cs -f pywal -s -q $thumbs/custom/custom-2.json' ]]"
wait_for "idle after the custom one" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .applying) == false ]]"
expect "file private" "$(stat -c %a "$thumbs/custom/custom-2.json")" "600"
expect "file in pywal's format" "$(jq -r '.special.background + " " + .colors.color12' "$thumbs/custom/custom-2.json")" "#101010 #E08030"
expect "theme follows Wallust's output" "$(tc)" "$orange_primary"
expect "the script not run to choose" "$(wc -l <"$tmp/script-runs")" "$runs_before"
expect "kept when the wallpaper changes" "$(ipc wallpaper apply "$walls/nature/deep/Montaña 10.jpg")" "ok"
wait_for "idle after the change" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .applying) == false ]]"
expect "custom applied after the script" "$(wc -l <"$tmp/script-runs") $(tail -n 1 "$tmp/wallust-log.applied")" "$((runs_before + 1)) cs -f pywal -s -q $thumbs/custom/custom-2.json"
expect "still on screen" "$(tc)" "$orange_primary"
expect "edit the chosen one" "$(ipc palettes edit custom-2 '{"color12":"#C050D0","color9":"#C050D0"}')" "ok"
wait_for "applied again" bash -c "[[ \$(jq -r .colors.color12 '$thumbs/custom/custom-2.json') == '#C050D0' ]]"
wait_for "idle after editing" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .applying) == false ]]"
expect "delete the chosen one" "$(ipc palettes remove custom-2)" "ok"
expect "back to Normal" "$(pal .style) $(ipc palettes customs | jq -c 'map(.id)')" ' ["custom-1"]'
expect "unknown one" "$(ipc palettes remove custom-2)" "palettes.error.unknown"
wait_for "idle at the end" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .applying) == false ]]"
# Chosen while a wallpaper is still being applied: applied when it ends.
expect "apply, then choose at once" "$(ipc wallpaper apply "$target") $(ipc palettes choose soft)" "ok ok"
wait_for "the style applied after the wallpaper" bash -c "[[ \$(tail -n 1 '$tmp/wallust-log.applied') == 'cs -f wallust -s -q $variants/'*.soft.wallust && \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .applying) == false ]]"
expect "back to normal once more" "$(ipc palettes choose normal)" "ok"
wait_for "idle once more" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .applying) == false ]]"
check "the user's Wallust configuration by default" test ! -e "$tmp/wallust-log.dirs"
stop_shell

section "a Wallust of their own for nested sessions"
start_shell PATH="$bin:$PATH" MAO_SHELL_WALLPAPER_SCRIPT="$tmp/palette.sh" MAO_SHELL_WALLPAPER_PATH_FILE="$pathfile" \
    WALLUST_LOG="$tmp/wallust-log" MAO_SHELL_WALLUST_DIR="$tmp/private-wallust"
ipc wallpaper refresh >/dev/null 2>&1 || true
wait_for "palettes of the current wallpaper" bash -c "[[ \$(qs ipc --pid $qs_pid call palettes status 2>/dev/null | jq -r .status) == ready ]]"
expect "choose soft" "$(ipc palettes choose soft)" "ok"
wait_for "applied with that configuration" bash -c "[[ \$(tail -n 1 '$tmp/wallust-log.dirs' 2>/dev/null) == '$tmp/private-wallust' ]]"
wait_for "idle with it" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .applying) == false ]]"
expect "back to normal" "$(ipc palettes choose normal)" "ok"
wait_for "idle again with it" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .applying) == false ]]"
stop_shell

section "failed palettes are tried again once per run"
stop_shell
# A palette that failed for a passing reason in an earlier run (say, a full disk).
one="$(find "$thumbs" -maxdepth 1 -name '*.wallust' -print -quit)"
one="${one%.wallust}"
rm -f "$one.json" "$one.wallust"
: >"$one.pbad"
calls_before=$(wc -l <"$tmp/wallust-log")
start_shell PATH="$bin:$PATH" MAO_SHELL_WALLPAPER_SCRIPT="$tmp/palette.sh" MAO_SHELL_WALLPAPER_PATH_FILE="$pathfile" \
    WALLUST_LOG="$tmp/wallust-log"
wait_for "ready again" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status 2>/dev/null | jq -r .status) == ready ]]"
ipc wallpaper refresh >/dev/null
wait_for "failed one tried again" bash -c "[[ \$(( \$(wc -l <'$tmp/wallust-log') - $calls_before )) -ge 1 && \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .palettesPending) == 0 ]]"
ipc wallpaper refresh >/dev/null
wait_for "scanned once more" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r '.scan + \" \" + (.palettesPending|tostring)') == 'ready 0' ]]"
expect "only the failed image, only once" "$(( $(wc -l <"$tmp/wallust-log") - calls_before ))" "1"
check "made this time" test -s "$one.json" -a -s "$one.wallust" -a ! -e "$one.pbad"

section "watched folder"
# A new image in the root folder is found, with its thumbnail and palette,
# without a refresh (the selector is never opened in this test).
images_before=$(qs ipc --pid "$qs_pid" call wallpaper status | jq -r .images)
magick -size 64x40 xc:'#0066aa' "$walls/new one.png"
wait_for "new image found by the watch" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r '.scan + \" \" + (.images|tostring) + \" \" + (.pending|tostring) + \" \" + (.palettesPending|tostring)') == 'ready $((images_before + 1)) 0 0' ]]"
expect "its palette made" "$(ipc wallpaper palette "$walls/new one.png" | jq -r 'has("color1")')" "true"
rm "$walls/new one.png"
wait_for "removed image dropped by the watch" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r '.scan + \" \" + (.images|tostring)') == 'ready $images_before' ]]"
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
expect "no Wallust, no palettes" "$(st .palettesStatus)" "unavailable"

finish
