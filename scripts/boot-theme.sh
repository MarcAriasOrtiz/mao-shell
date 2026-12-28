#!/usr/bin/env bash
# mao-shell's look for the boot menu (rEFInd): a still image of the wallpaper
# in a thin frame, and each system on its own plate, in the desktop's colours.
# Every command that needs root is shown, and sudo asks for it.
#
#   themes/mao-shell                 the theme, beside the others of rEFInd
#   refind.conf                      its theme line, and the icons its entries
#                                    take from that theme, point to this one;
#                                    the lines from before stay as comments
#   refind.conf.before-mao-shell     the whole file as it was
#
# What starts each system is never changed. rEFInd cannot follow the desktop by
# itself: apply it again after changing the wallpaper.
#
# Usage: mao-shell boot-theme apply|revert|status [--dry-run]
#        boot-theme.sh preview FILE   the menu as an image, without root
#   --look TEXT   the colours and wallpaper (bootThemeLogic.js) instead of
#                 asking the running mao-shell

set -euo pipefail

app="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
# Tests: another rEFInd, without sudo.
refind="${MAO_SHELL_REFIND_DIR:-}"
added="# mao-shell added the next line"
replaced="# mao-shell replaced: "
action="" dry_run=0 look="" preview="" work=""

say() { echo "boot-theme: $*"; }
die() { say "$*" >&2; exit 1; }

while [[ $# -gt 0 ]]; do
    case "$1" in
    --dry-run) dry_run=1 ;;
    -h | --help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    --look) look="${2:-}"; shift ;;
    preview) action=preview; preview="${2:-}"; shift ;;
    apply | revert | status) action="$1" ;;
    *) die "unknown option $1" ;;
    esac
    shift
done
[[ -n "$action" ]] || die "apply, revert, status or preview?"
[[ $EUID -ne 0 || -n "$refind" ]] || die "run it as your user; it asks for sudo itself"

if [[ -z "$refind" ]]; then
    for dir in /boot/EFI/refind /boot/efi/EFI/refind /efi/EFI/refind; do
        if [[ -r "$dir/refind.conf" ]]; then refind="$dir"; break; fi
    done
fi
conf="$refind/refind.conf"
theme="$refind/themes/mao-shell"

as_root() {
    local -a command=("$@")
    [[ -n "${MAO_SHELL_REFIND_DIR:-}" ]] || command=(sudo "$@")
    echo "+ ${command[*]}"
    [[ $dry_run -eq 1 ]] || "${command[@]}"
}

ask_look() {
    [[ -n "$look" ]] || look="$(timeout 5 qs -p "$app/shell.qml" ipc call bootTheme look 2>/dev/null || true)"
    [[ -n "$look" ]] || die "mao-shell is not running, so its colours are not known; nothing was changed"
}
value() { sed -n "s/^$1=//p" <<<"$look" | head -1; }
colour() {
    local found; found="$(value "$1")"
    [[ "$found" =~ ^#[0-9A-Fa-f]{6}$ ]] || die "not a colour for $1: $found"
    echo "$found"
}
whole() {
    local found; found="$(value "$1")"
    [[ "$found" =~ ^[0-9]{3,5}$ ]] || die "not a size for $1: $found"
    echo "$found"
}

# An icon on its plate: SOURCE OUT BOX LOGO [COLOUR]
plate() {
    local -a tint=()
    [[ -z "${5:-}" ]] || tint=(-fill "$5" -colorize 100)
    magick -size "$3x$3" xc:none -fill "$glass" -stroke "$border" -strokewidth 2 \
        -draw "roundrectangle 1,1 $(($3 - 2)),$(($3 - 2)) $(($3 / 6)),$(($3 / 6))" \
        '(' -background none -density 400 "$1" -trim +repage -resize "$4x$4" "${tint[@]}" ')' \
        -gravity center -composite -strip "PNG32:$2"
}
ring() {
    magick -size "$2x$2" xc:none -fill none -stroke "$primary" -strokewidth "$3" \
        -draw "roundrectangle $3,$3 $(($2 - $3 - 1)),$(($2 - $3 - 1)) $(($2 * 19 / 100)),$(($2 * 19 / 100))" -strip "PNG32:$1"
}

# Waits for the images being made at the same time.
jobs_made=()
settle() {
    local job
    for job in "${jobs_made[@]}"; do wait "$job" || die "an image could not be made; nothing was changed"; done
    jobs_made=()
}

# The theme in $1. rEFInd draws a tile of 9/8 behind a big icon and of 4/3
# behind a small one; with these sizes it scales nothing.
render() {
    local out="$1" picture margin radius hole name icon wallpaper opacity
    command -v magick >/dev/null || die "ImageMagick is needed to make the images; nothing was changed"
    surface="$(colour surface)" text="$(colour text)" primary="$(colour primary)" border="$(colour border)"
    width="$(whole width)" height="$(whole height)"
    opacity="$(value opacity)"
    [[ "$opacity" =~ ^[01](\.[0-9]+)?$ ]] || opacity=1
    glass="$surface$(LC_ALL=C awk -v o="$opacity" 'BEGIN { if (o < 0.7) o = 0.7; if (o > 1) o = 1; printf "%02X", o * 255 }')"
    big=$((height * 192 / 1440 / 8 * 8)) small=$((height * 64 / 1440 / 3 * 3))
    ((big >= 128)) || big=128
    ((small >= 48)) || small=48
    big_tile=$((big * 9 / 8)) small_tile=$((small * 4 / 3))
    margin=$((height * 16 / 1440)) radius=$((height * 26 / 1440))
    mkdir -p "$out/icons"

    # Through a link, so that nothing in its name means anything to magick.
    wallpaper="$(value background)" picture="$work/picture.png"
    if [[ -n "$wallpaper" && -r "$wallpaper" ]]; then
        ln -sfn "$wallpaper" "$work/wallpaper"
        magick "$work/wallpaper[0]" -auto-orient -background "$surface" -alpha remove -alpha off \
            -resize "${width}x$height^" -gravity center -extent "${width}x$height" "$picture" || die "the wallpaper cannot be read; nothing was changed"
    else
        magick -size "${width}x$height" "xc:$surface" "$picture"
    fi
    hole="roundrectangle $margin,$margin $((width - margin - 1)),$((height - margin - 1)) $radius,$radius"
    local -a frame=(-size "${width}x$height" "xc:$surface")
    [[ "$(value blur)" != true ]] || frame=("$picture" -resize "$((width / 6))x$((height / 6))!" -blur 0x7 -resize "${width}x$height!" -fill "$surface" -colorize 80)
    # A mask with transparency would show the picture everywhere.
    magick '(' "${frame[@]}" ')' "$picture" '(' -size "${width}x$height" xc:black -fill white -draw "$hole" -alpha off ')' -composite \
        -fill none -stroke "$border" -strokewidth 2 -draw "$hole" -strip "PNG24:$out/background.png" &
    jobs_made+=($!)

    # rEFInd's own icons first, in their colours; then the ones drawn here.
    for icon in "$refind"/icons/os_*.png; do
        [[ -r "$icon" ]] || continue
        ((${#jobs_made[@]} < 6)) || settle
        plate "$icon" "$out/icons/$(basename "$icon")" "$big" $((big * 11 / 20)) &
        jobs_made+=($!)
    done
    settle
    plate "$app/themes/refind/icons/os_arch.svg" "$out/icons/os_arch.png" "$big" $((big / 2)) "$text"
    plate "$app/themes/refind/icons/os_win.svg" "$out/icons/os_win.png" "$big" $((big / 2)) "$text"
    for name in win8 win10 win11; do cp "$out/icons/os_win.png" "$out/icons/os_$name.png"; done
    plate "$app/assets/icons/terminal.svg" "$out/icons/os_linux.png" "$big" $((big / 2)) "$text"
    plate "$app/assets/icons/unknown.svg" "$out/icons/os_unknown.png" "$big" $((big / 2)) "$text"
    while read -r name icon; do
        plate "$app/assets/icons/$icon.svg" "$out/icons/func_$name.png" "$small" $((small * 11 / 20)) "$text"
    done <<<$'shutdown power\nreset reboot\nfirmware settings\nexit logout\nabout info'
    ring "$out/icons/selection_big.png" "$big_tile" $((big / 38))
    ring "$out/icons/selection_small.png" "$small_tile" $((big / 48))
    printf '%s\n' "$look" >"$out/look"
}

# rEFInd's file as it was before mao-shell, from the one it has now.
original() {
    awk -v added="$added" -v replaced="$replaced" '
        skip { skip = 0; next }
        $0 == added { skip = 1; next }
        index($0, replaced) == 1 { print substr($0, length(replaced) + 1); skip = 1; next }
        { print }' "$1"
}

# With mao-shell's theme, from the original: the last theme it includes, and
# the entries icons that mao-shell also has. $2: the theme made.
themed() {
    local have; have="$(cd "$2/icons" && printf '%s ' *.png)"
    awk -v added="$added" -v replaced="$replaced" -v have=" $have" -v last="$(grep -nE '^[[:space:]]*include[[:space:]]+"?[^"]*theme' "$1" | tail -1 | cut -d: -f1)" '
        NR == last { print replaced $0; print "include themes/mao-shell/theme.conf"; next }
        /^[ \t]*icon[ \t]/ {
            name = $0; sub(/[ \t\r"]+$/, "", name); sub(/.*[\/\\]/, "", name)
            if (index(have, " " name " ")) {
                match($0, /^[ \t]*/)
                print replaced $0; print substr($0, 1, RLENGTH) "icon /EFI/refind/themes/mao-shell/icons/" name; next
            }
        }
        { print }
        END { if (last == "") { print added; print "include themes/mao-shell/theme.conf" } }' "$1"
}

settings() {
    local before tools=""
    # The theme from before says which tools show; its other values are ours.
    before="$(sed -nE 's/^[[:space:]]*include[[:space:]]+"?([^"]*theme[^"[:space:]]*).*/\1/p' "$1" | tail -1)"
    if [[ -n "$before" && -r "$refind/$before" ]]; then tools="$(grep -E '^[[:space:]]*showtools[[:space:]]' "$refind/$before" | tail -1 || true)"; fi
    cat <<EOF
# Written by mao-shell boot-theme.
hideui hints,label,badges
icons_dir themes/mao-shell/icons
banner themes/mao-shell/background.png
banner_scale fillscreen
big_icon_size $big
small_icon_size $small
selection_big themes/mao-shell/icons/selection_big.png
selection_small themes/mao-shell/icons/selection_small.png
EOF
    if [[ -n "$tools" ]]; then echo "$tools"
    elif ! grep -qE '^[[:space:]]*showtools[[:space:]]' "$1"; then echo "showtools shutdown"; fi
}

# Puts a new refind.conf in place in one step.
put_conf() {
    as_root cp "$1" "$conf.new"
    as_root sync
    as_root mv -f "$conf.new" "$conf"
}

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

case "$action" in
status)
    # One word, which BootThemeService reads.
    if [[ -z "$refind" || ! -r "$conf" ]]; then echo missing
    elif ! grep -qx "include themes/mao-shell/theme.conf" "$conf" || [[ ! -r "$theme/theme.conf" ]]; then echo off
    elif [[ -n "$look" && "$(cat "$theme/look" 2>/dev/null)" != "$look" ]]; then echo outdated
    else echo applied; fi
    ;;
preview)
    [[ -n "$preview" ]] || die "preview needs a file"
    ask_look
    render "$work/theme"
    # Two systems as an example: this one and Windows.
    system="os_$(sed -n 's/^ID="\{0,1\}\([a-z0-9._-]*\)"\{0,1\}$/\1/p' /etc/os-release).png"
    [[ -f "$work/theme/icons/$system" ]] || system=os_linux.png
    x=$(((width - 2 * big_tile - 8) / 2)) y=$(((height - big_tile) / 2)) in=$(((big_tile - big) / 2))
    magick "$work/theme/background.png" "$work/theme/icons/selection_big.png" -geometry "+$x+$y" -composite \
        "$work/theme/icons/$system" -geometry "+$((x + in))+$((y + in))" -composite \
        "$work/theme/icons/os_win.png" -geometry "+$((x + big_tile + 8 + in))+$((y + in))" -composite \
        "$work/theme/icons/func_shutdown.png" -geometry "+$(((width - small) / 2))+$((y + big_tile + 16 + (small_tile - small) / 2))" -composite \
        -resize 1600x "PNG24:$work/preview"
    mkdir -p "$(dirname "$preview")"
    mv -f "$work/preview" "$preview"
    ;;
apply)
    [[ -n "$refind" && -r "$conf" ]] || die "rEFInd was not found, or its refind.conf cannot be read"
    ask_look
    say "making the images..."
    render "$work/mao-shell"
    original "$conf" >"$work/before"
    settings "$work/before" >"$work/mao-shell/theme.conf"
    themed "$work/before" "$work/mao-shell" >"$work/after"
    # The way back is tried before anything changes.
    original "$work/after" | cmp -s - "$work/before" || die "refind.conf cannot be changed safely; nothing was changed"
    needed="$(du -sk "$work/mao-shell" | cut -f1)" free="$(df -Pk "$refind" | awk 'NR == 2 { print $4 }')"
    ((free > needed * 2 + 10240)) || die "not enough free space beside rEFInd; nothing was changed"
    say "refind.conf changes like this:"
    diff "$work/before" "$work/after" || true
    as_root mkdir -p "$refind/themes"
    as_root rm -rf "$theme.new"
    as_root cp -R "$work/mao-shell" "$theme.new"
    [[ $dry_run -eq 1 ]] || diff -r "$work/mao-shell" "$theme.new" >/dev/null || die "the copy is not right; the boot menu is as it was"
    as_root cp "$work/before" "$conf.before-mao-shell"
    as_root rm -rf "$theme"
    as_root mv "$theme.new" "$theme"
    put_conf "$work/after"
    [[ $dry_run -eq 1 ]] || say "applied; it shows the next time the computer starts"
    ;;
revert)
    [[ -n "$refind" && -r "$conf" ]] || die "rEFInd was not found, or its refind.conf cannot be read"
    original "$conf" >"$work/before"
    # The file first: it never names a theme that is not there.
    cmp -s "$conf" "$work/before" || put_conf "$work/before"
    as_root rm -rf "$theme" "$theme.new" "$conf.before-mao-shell"
    [[ $dry_run -eq 1 ]] || say "the boot menu from before is back"
    ;;
esac
if [[ $dry_run -eq 0 && ("$action" == apply || "$action" == revert) ]]; then
    timeout 5 qs -p "$app/shell.qml" ipc call bootTheme refresh >/dev/null 2>&1 || true
fi
