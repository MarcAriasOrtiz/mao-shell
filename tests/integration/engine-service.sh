#!/usr/bin/env bash
# Integration test for services/wallpaper/EngineService.qml (P5-032),
# headless, with a temporary Wallpaper Engine library and a fake
# linux-wallpaperengine, awww and Wallust: the user's wallpaper never changes.
#
# - the library is found through Steam, or from the folder set by hand;
#   what cannot be shown is refused;
# - the program gets a corrected copy of the effects; Steam's stay as they are;
# - applying: always silent, a video without any sound server; the capture is
#   kept and applied through awww and Wallust; the choice is saved;
# - the previous background ends only once the next one is on screen;
# - one that fails leaves the previous one; one that stops is started again;
# - paused while the session is locked; restored at start; stopped by a
#   normal image; ended with the shell, also when it is killed.

set -euo pipefail

TEST_NAME="engine-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

runs="$tmp/runs"
stop_fakes() { [[ -f "$runs" ]] && awk '{print $1}' "$runs" | while read -r p; do grep -qa "$tmp" "/proc/$p/cmdline" 2>/dev/null && kill -9 "$p"; done || true; }
trap 'stop_shell; stop_fakes; cleanup' EXIT

command -v magick >/dev/null || { echo "engine-service: ImageMagick not installed, skipped"; exit 0; }
command -v setpriv >/dev/null || { echo "engine-service: setpriv not installed, skipped"; exit 0; }

lib="$tmp/my disk/steamapps/workshop/content/431960" effects="$tmp/my disk/steamapps/common/wallpaper_engine/assets" walls="$tmp/walls" bin="$tmp/bin" stills="$tmp/cache/mao-shell/wallpapers/stills"
# Steam in the home, its library on another disk.
home="$tmp/home"
mkdir -p "$home/.local/share/Steam/steamapps" "$effects/shaders"
printf '"libraryfolders"\n{\n\t"0"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n\t"1"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n}\n' "$home/.local/share/Steam" "$tmp/my disk" >"$home/.local/share/Steam/steamapps/libraryfolders.vdf"
printf 'float ComputeSoftBlend() { return 1.0; }' >"$effects/shaders/common_softblending.h"
printf 'other' >"$effects/other.frag"
mkdir -p "$lib"/{100,200,300,400,500} "$walls" "$bin" "$tmp/wallust" "$tmp/pam"
printf 'auth required pam_permit.so\n' >"$tmp/pam/mao-shell-lock"
printf '\xef\xbb\xbf{"type":"scene","title":"Bosque","file":"scene.json","preview":"p.jpg"}' >"$lib/100/project.json"
printf '{"type":"Video","title":"Mar","file":"m.mp4","preview":"p.jpg"}' >"$lib/200/project.json"
printf '{"type":"web","title":"Página","file":"index.html","preview":"p.jpg"}' >"$lib/300/project.json"
printf '{"type":"scene","title":"Roto","file":"scene.json","preview":"p.jpg"}' >"$lib/400/project.json"
printf '{"title":"Sin tipo"}' >"$lib/500/project.json"
magick -size 64x40 xc:'#336699' "$walls/normal.png"
magick -size 64x40 xc:'#884422' "$tmp/frame.jpg"

# Fake engine: records its process, sound servers and arguments, then makes
# the capture. The broken one (400) exits at once.
cat >"$bin/linux-wallpaperengine" <<EOF
#!/usr/bin/bash
args="\$*"
echo "\$\$ pulse=\${PULSE_SERVER:-default} \$args" >>"$runs"
[[ "\$args" == *"/400"* ]] && { echo "cannot load" >&2; exit 3; }
while [[ \$# -gt 0 ]]; do [[ "\$1" == --screenshot ]] && cap="\$2"; shift; done
sleep 0.3
cp "$tmp/frame.jpg" "\$cap"
while :; do sleep 0.1; done
EOF
cat >"$bin/awww" <<EOF
#!/bin/sh
if [ "\$1" = query ]; then
    echo ": X: 1920x1080, scale: 1, currently displaying: image: \$(cat "$tmp/shown" 2>/dev/null)"
    exit 0
fi
[ -e "$tmp/awww-fails" ] && exit 1
for last; do :; done
printf '%s' "\$last" >"$tmp/shown"
EOF
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s"\n' "$tmp/wallust-calls" >"$bin/wallust"
chmod +x "$bin"/*

mkdir -p "$(dirname "$cfg")"
jq -n --arg d "$walls" '{ version: 1, wallpaper: { directory: $d } }' >"$cfg"

begin() {
    start_shell HOME="$home" MAO_SHELL_ENGINE_HOME="$home" PATH="$bin:$PATH" MAO_SHELL_ENGINE_SCREEN=T1 MAO_SHELL_WALLUST_DIR="$tmp/wallust" MAO_SHELL_PAM_DIR="$tmp/pam" MAO_SHELL_DEV_MODULE=tests/modules/LockProbe.qml
    wait_for "started" bash -c "[[ \$(qs ipc --pid $qs_pid call animated status 2>/dev/null | jq -r '.status + (.items|tostring)') == ready4 ]]"
}
st() { ipc animated status | jq -r "$1"; }
on_screen() { wait_for "$1 on screen" bash -c "[[ \$(qs ipc --pid $qs_pid call animated status | jq -r '.current + \" \" + (.starting|tostring)') == '$1 false' ]]"; }
last_pid() { tail -1 "$runs" | cut -d' ' -f1; }
state() { awk '/^State/ {print $2}' "/proc/$1/status" 2>/dev/null || echo gone; }

mkdir -p "$tmp/login"
printf 'video' >"$lib/200/m.mp4"
login_has() { grep -q -- "^$1=" "$tmp/login/theme.conf.user" 2>/dev/null; }

section "library"
begin
expect "by name, the one without type left out" "$(ipc animated items '' | jq -c 'map([.name, .supported])')" '[["Bosque",true],["Mar",true],["Página",false],["Roto",true]]'
expect "found through Steam's list of libraries" "$(st .folder)" "$lib"
expect "search without accents" "$(ipc animated items 'pagina' | jq length)" "1"
expect "web refused" "$(ipc animated apply 300)" "wallpaper.engine.error.unsupported"
expect "unknown refused" "$(ipc animated apply '1;id')" "wallpaper.error.notFound"
check "nothing ran" test ! -e "$runs"

section "apply"
expect "scene" "$(ipc animated apply 100)" "ok"
on_screen 100
first="$(last_pid)"
own="$tmp/cache/mao-shell/wallpapers/engine-assets"
check "with the corrected effects" grep -q -- "--assets-dir $own " "$runs"
expect "corrected" "$(head -1 "$own/shaders/common_softblending.h") $(tail -1 "$own/shaders/common_softblending.h")" "#ifdef SOFTBLEND_DEPTH_SAMPLER #endif"
expect "Steam's own unchanged" "$(cat "$effects/shaders/common_softblending.h")" "float ComputeSoftBlend() { return 1.0; }"
expect "the rest linked" "$(stat -c %i "$own/other.frag")" "$(stat -c %i "$effects/other.frag")"
check "silent" grep -q -- '--silent' "$runs"
wait_for "its image under it" bash -c "[[ \$(cat '$tmp/shown') == '$stills/100.jpg' ]]"
wait_for "Wallust took the image" grep -q 'stills/small/100.jpg' "$tmp/wallust-calls"
expect "image private" "$(stat -c %a "$stills/100.jpg")" "600"
wait_for "choice saved" bash -c "[[ \$(jq -r .wallpaper.engine.current '$cfg') == 100 ]]"
wait_for "gallery scanned" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper status | jq -r .scan) == ready ]]"
expect "not in the gallery" "$(ipc wallpaper images '' | jq -c .)" '["normal.png"]'
expect "video" "$(ipc animated apply 200)" "ok"
check "the first one stays meanwhile" test "$(state "$first")" != gone
on_screen 200
wait_for "then it ends" bash -c "! kill -0 $first"
check "video without a sound server" bash -c "tail -1 '$runs' | grep -q 'pulse=/nonexistent.*--no-audio-processing'"

section "the login screen's background (P5-036)"
wait_for "the video, copied" cmp -s "$lib/200/m.mp4" "$tmp/login/video"
wait_for "and its image" cmp -s "$stills/200.jpg" "$tmp/login/background"
wait_for "both named" login_has video
expect "readable by SDDM" "$(stat -c %a "$tmp/login/background" "$tmp/login/theme.conf.user" | tr '\n' ' ')" "644 644 "
expect "still image only" "$(ipc config set login.video false)" "ok"
wait_for "no video" bash -c "! [[ -e '$tmp/login/video' ]] && ! grep -q '^video=' '$tmp/login/theme.conf.user'"
check "the image stays" login_has background
expect "video again" "$(ipc config set login.video true)" "ok"

section "effects changed by Steam"
rm "$effects/other.frag"; printf 'new' >"$effects/other.frag"
expect "refresh" "$(ipc animated refresh)" "ok"
wait_for "copied again" grep -q new "$own/other.frag"

section "failures"
second="$(last_pid)"
expect "broken" "$(ipc animated apply 400)" "ok"
wait_for "reported" bash -c "[[ \$(qs ipc --pid $qs_pid call animated status | jq -r .error) == wallpaper.engine.error.failed ]]"
expect "the previous one stays" "$(st .current)" "200"
check "running" kill -0 "$second"
kill -9 "$second"
wait_for "ended by itself" bash -c "[[ \$(qs ipc --pid $qs_pid call animated status | jq -r .current) == '' ]]"
sleep 4
on_screen 200

section "settings and lock"
expect "fps" "$(ipc config set wallpaper.engine.fps 45)" "ok"
wait_for "started again" bash -c "tail -1 '$runs' | grep -q -- '--fps 45'"
on_screen 200
pid="$(last_pid)"
expect "lock" "$(ipc lock lock)" "ok"
wait_for "paused" bash -c "grep -q '^State:.T' /proc/$pid/status"
expect "submit" "$(ipc lockProbe submit x)" "ok"
wait_for "goes on" bash -c "! grep -q '^State:.T' /proc/$pid/status"

section "with the shell"
expect "lock again" "$(ipc lock lock)" "ok"
wait_for "paused again" bash -c "grep -q '^State:.T' /proc/$pid/status"
kill -9 "$qs_pid"; wait "$qs_pid" 2>/dev/null || true; qs_pid=""
wait_for "a paused one ends with a killed shell" bash -c "! kill -0 $pid"
calls="$(wc -l <"$tmp/wallust-calls")"
begin
on_screen 200
pid="$(last_pid)"

section "a normal image"
wait_for "scanned" bash -c "[[ \$(qs ipc --pid $qs_pid call wallpaper images normal) == '[\"normal.png\"]' ]]"
expect "its image was still there: not applied again" "$(tail -n "+$((calls + 1))" "$tmp/wallust-calls" | grep -c "cs -f\|run -s /\|run -s $stills" || true)" "0"
touch "$tmp/awww-fails"
expect "apply fails" "$(ipc wallpaper apply "$walls/normal.png")" "ok"
wait_for "back to the background" bash -c "[[ \$(tail -1 '$runs' | cut -d' ' -f1) != $pid ]]"
on_screen 200
pid="$(last_pid)"
rm "$tmp/awww-fails"
expect "apply" "$(ipc wallpaper apply "$walls/normal.png")" "ok"
wait_for "the background ends" bash -c "! kill -0 $pid"
wait_for "no choice saved" bash -c "[[ \$(jq -r '.wallpaper.engine.current // \"\"' '$cfg') == '' ]]"
expect "shown" "$(cat "$tmp/shown")" "$walls/normal.png"
expect "status" "$(st '.current + .saved')" ""
wait_for "the login screen follows" bash -c "cmp -s '$walls/normal.png' '$tmp/login/background' && ! [[ -e '$tmp/login/video' ]]"

section "folder set by hand"
items() { wait_for "$1" bash -c "[[ \$(qs ipc --pid $qs_pid call animated status | jq -r .items) == $2 ]]"; }
expect "missing folder" "$(ipc config set wallpaper.engine.directory '"/nowhere"')" "ok"
items "nothing there" 0
expect "Wallpaper Engine's folder" "$(ipc config set wallpaper.engine.directory "\"${effects%/assets}\"")" "ok"
items "its library" 4
expect "library" "$(ipc config set wallpaper.engine.directory "\"$lib\"")" "ok"
expect "Steam library's folder" "$(ipc config set wallpaper.engine.directory "\"$tmp/my disk\"")" "ok"
items "its library too" 4

finish
