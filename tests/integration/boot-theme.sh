#!/usr/bin/env bash
# Integration test of the boot menu's look (P5-037): scripts/boot-theme.sh on a
# made-up rEFInd in a temporary folder, without sudo, and BootThemeService with
# a terminal that only runs its command. The real /boot is never touched.

set -euo pipefail

TEST_NAME="boot-theme"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
trap 'stop_shell; cleanup' EXIT

if ! command -v magick >/dev/null; then
    echo "  skipped: ImageMagick is not installed"
    exit 0
fi

export MAO_SHELL_REFIND_DIR="$tmp/refind"
script="$repo_root/scripts/boot-theme.sh"
conf="$tmp/refind/refind.conf"
theme="$tmp/refind/themes/mao-shell"
mkdir -p "$tmp/refind/icons" "$tmp/refind/themes/mine/icons" "$tmp/bin"
magick -size 128x128 xc:none -fill red -draw "circle 64,64 64,10" "$tmp/refind/icons/os_debian.png"
printf 'banner themes/mine/bg.png\nshowtools shutdown, reboot\n' >"$tmp/refind/themes/mine/theme.conf"
# A comment, tabs, a Windows line end, an icon only the other theme has.
cat >"$conf" <<'EOF'
# include themes/commented/theme.conf
timeout 20
resolution max
menuentry "Arch Linux" {
    icon /EFI/refind/themes/mine/icons/os_arch.png
    loader /vmlinuz-linux
    options "root=UUID=1 rw quiet"
}
menuentry Other {
	icon /EFI/refind/themes/mine/icons/os_mine.png
	loader /other.efi
}
include themes/mine/theme.conf
EOF
printf 'scan_all_linux_kernels false\r\n' >>"$conf"
cp "$conf" "$tmp/original.conf"
# A name that would mean something to magick or a shell.
wall="$tmp/%d [1] \$(touch x).png"
magick -size 640x360 xc:white "$tmp/white.png"
mv "$tmp/white.png" "$wall"
look() { printf 'design=1\nsurface=%s\ntext=#EDF2F5\nprimary=#B48EAD\nborder=#2B2C2F\nopacity=0.8\nblur=true\nwidth=1280\nheight=720\nbackground=%s' "${1:-#000004}" "${2:-$wall}"; }
state() { "$script" status --look "$(look "$@")"; }
pixel() { magick "$1" -format "%[fx:round(255*p{$2}.r)]" info:; }

section "refusals"
expect "not applied yet" "$(state)" "off"
check "a colour that is not one" bash -c "! '$script' apply --look '$(look 'red;')' >/dev/null 2>&1"
echo text >"$tmp/broken.png"
check "a wallpaper that is not an image" bash -c "! '$script' apply --look '$(look '#000004' "$tmp/broken.png")' >/dev/null 2>&1"
"$script" apply --dry-run --look "$(look)" >/dev/null
check "nothing changed, nor with --dry-run" bash -c "cmp '$conf' '$tmp/original.conf' && ! [[ -e '$theme' ]]"

section "apply"
"$script" apply --look "$(look)" >/dev/null
expect "applied" "$(state)" "applied"
expect "outdated with other colours" "$(state '#101010')" "outdated"
expect "only the theme and the icon change" "$(diff "$tmp/original.conf" "$conf" | grep -c '^<')" "2"
expect "the entry's icon" "$(grep -c '^    icon /EFI/refind/themes/mao-shell/icons/os_arch.png$' "$conf")" "1"
check "an icon mao-shell does not have stays" grep -q "themes/mine/icons/os_mine.png" "$conf"
expect "the tools from before" "$(tail -1 "$theme/theme.conf")" "showtools shutdown, reboot"
expect "the size of the screen" "$(magick identify -format '%wx%h' "$theme/background.png")" "1280x720"
expect "the wallpaper inside" "$(pixel "$theme/background.png" 640,360)" "255"
check "a dark frame" test "$(pixel "$theme/background.png" 640,2)" -lt 80
check "every image it names" bash -c "cd '$tmp/refind' && sed -nE 's/^(banner|selection_[a-z]+) (.*png)$/\2/p' '$theme/theme.conf' | while read -r f; do [[ -s \$f ]] || exit 1; done"
expect "a system rEFInd has an icon for" "$(magick identify -format '%wx%h' "$theme/icons/os_debian.png")" "$(magick identify -format '%wx%h' "$theme/icons/os_arch.png")"
check "the file from before is kept" cmp "$conf.before-mao-shell" "$tmp/original.conf"
cp "$conf" "$tmp/once.conf"
"$script" apply --look "$(look '#101010')" >/dev/null
check "again: the same file" cmp "$conf" "$tmp/once.conf"
expect "with the new colours" "$(state '#101010')" "applied"
check "nothing left behind" bash -c "! compgen -G '$tmp/refind/*.new' && ! [[ -e '$theme.new' ]] && ! [[ -e x ]]"

section "revert"
echo "timeout 5" >>"$conf"
"$script" revert >/dev/null
check "the file from before, with what was added since" cmp "$conf" <(cat "$tmp/original.conf"; echo "timeout 5")
check "without the theme or the copy" bash -c "! [[ -e '$theme' || -e '$conf.before-mao-shell' ]]"
"$script" revert >/dev/null
printf 'timeout 20\n' >"$conf"
"$script" apply --look "$(look '#000004' /none.png)" >/dev/null
expect "without a theme before" "$(tail -1 "$conf")" "include themes/mao-shell/theme.conf"
expect "one tool" "$(tail -1 "$theme/theme.conf")" "showtools shutdown"
"$script" revert >/dev/null
expect "back" "$(cat "$conf")" "timeout 20"

section "the service"
cat >"$tmp/bin/myterm" <<EOF
#!/bin/sh
shift
"\$@" </dev/null >"$tmp/terminal.out" 2>&1
echo done >>"$tmp/terminal.out"
EOF
chmod +x "$tmp/bin/myterm"
boot_is() { [[ "$(ipc bootTheme status)" == "$1" ]]; }
start_shell TERMINAL="$tmp/bin/myterm"
wait_for "not applied" boot_is off
expect "its look" "$(ipc bootTheme look | head -1)" "design=1"
expect "preview" "$(ipc bootTheme preview)" "ok"
wait_for "made" boot_is "off ready"
check "an image, without touching rEFInd" bash -c "magick identify '$tmp/cache/mao-shell/boot-preview.png' && ! [[ -e '$theme' ]]"
wait_for "terminal found" bash -c "qs ipc --pid $qs_pid call applications status | grep -q myterm"
expect "apply" "$(ipc bootTheme apply)" "ok"
wait_for "in the terminal, which waits" grep -q "Pulsa Intro\|Press Enter" "$tmp/terminal.out"
ipc bootTheme refresh >/dev/null
wait_for "applied" boot_is "applied ready"
expect "revert" "$(ipc bootTheme revert)" "ok"
wait_for "reverted" bash -c "! [[ -e '$theme' ]]"
ipc bootTheme refresh >/dev/null
wait_for "off again" boot_is "off ready"
stop_shell
rm -r "$tmp/refind"
start_shell
wait_for "without rEFInd" boot_is missing
expect "nothing to apply" "$(ipc bootTheme apply)" "error: settings.boot.missing"

finish
