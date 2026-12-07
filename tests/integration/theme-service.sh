#!/usr/bin/env bash
# Integration test for services/theme/ThemeService.qml.
#
# Checks that the theme service starts with the fallback palette and that
# accessibility settings changed through ConfigService reach the tokens at
# runtime, without restarting the shell.

set -euo pipefail

TEST_NAME="theme-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

theme_get() { ipc theme get "$1"; }
theme_is() { [[ "$(theme_get "$1")" == "$2" ]]; }
theme_differs() { [[ "$(theme_get "$1")" != "$(theme_get "$2")" ]]; }
theme_status_is() { [[ "$(ipc theme status)" == "$1" ]]; }

# intermediate_seen FROM TO: samples the shown surface colour for 0.8 s and
# succeeds when a value other than FROM and TO appears (a running transition).
intermediate_seen() {
    local v
    for _ in $(seq 1 16); do
        v="$(theme_get surface)"
        [[ "$v" != "$1" && "$v" != "$2" ]] && return 0
        sleep 0.05
    done
    return 1
}

no_intermediate() { ! intermediate_seen "$1" "$2"; }

# write_palette BACKGROUND: writes a valid Wallust-template palette file.
write_palette() {
    mkdir -p "$(dirname "$palette")"
    jq -n --arg bg "$1" '{source: "wallust", background: $bg, foreground: "#E9E3D9",
        color0: "#464747", color1: "#4C473F", color2: "#524A44", color3: "#88475A",
        color4: "#7A6F5F", color5: "#627D6B", color6: "#90836F", color7: "#D7CEC1",
        color8: "#979087", color9: "#665F54", color10: "#6D635B", color11: "#B55F78",
        color12: "#A2947E", color13: "#82A78F", color14: "#C1AF93", color15: "#D7CEC1"}' >"$palette.tmp"
    mv "$palette.tmp" "$palette"
}

start_shell

section "startup"
wait_for "config ready" bash -c "[[ \"\$(qs ipc --pid $qs_pid call config status)\" == ready ]]"
expect "status" "$(ipc theme status)" "ready (palette: fallback)"
expect "surface from fallback palette" "$(theme_get surface)" "#16161c"
expect "normal duration" "$(theme_get durationNormal)" "220"
check "muted text differs from text" theme_differs textMuted text
expect "unknown token" "$(theme_get nope)" ""

section "reduced motion propagates"
expect "enable reduced motion" "$(ipc config set accessibility.reducedMotion true)" "ok"
wait_for "durations become 0" theme_is durationNormal "0"
expect "duration alias follows" "$(theme_get duration)" "0"
expect "fades kept short" "$(theme_get motion)/$(theme_get fadeDuration)" "reduced/120"
expect "disable reduced motion" "$(ipc config set accessibility.reducedMotion false)" "ok"
wait_for "durations restored" theme_is durationNormal "220"
expect "full motion" "$(theme_get motion)/$(theme_get fadeDuration)" "full/180"
expect "animations off" "$(ipc config set accessibility.animations false)" "ok"
wait_for "everything instant" theme_is fadeDuration "0"
expect "off level" "$(theme_get motion)/$(theme_get durationNormal)/$(theme_get elasticOvershoot)" "off/0/0"
expect "animations on" "$(ipc config set accessibility.animations true)" "ok"
wait_for "fades back" theme_is fadeDuration "180"

section "high contrast propagates"
normal_muted="$(theme_get textMuted)"
expect "enable high contrast" "$(ipc config set accessibility.highContrast true)" "ok"
wait_for "muted text equals text" bash -c "[[ \"\$(qs ipc --pid $qs_pid call theme get textMuted)\" == \"\$(qs ipc --pid $qs_pid call theme get text)\" ]]"
expect "opaque surfaces" "$(theme_get surfaceOpacity)" "1"
expect "blur disabled" "$(theme_get blurEnabled)" "false"
expect "disable high contrast" "$(ipc config set accessibility.highContrast false)" "ok"
wait_for "muted text restored" theme_is textMuted "$normal_muted"

section "wallust palette"
check "no palette file yet" test ! -e "$palette"
wait_for "palette directory prepared for watching" test -d "$(dirname "$palette")"
write_palette "#202121"
wait_for "wallust palette in use" theme_status_is "ready (palette: wallust)"
expect "surface target from wallust background" "$(ipc theme targetColor surface)" "#202121"
wait_for "transition reaches target" theme_is surface "#202121"
write_palette "#101418"
wait_for "palette change picked up" bash -c "[[ \"\$(qs ipc --pid $qs_pid call theme targetColor surface)\" == '#101418' ]]"
wait_for "second transition reaches target" theme_is surface "#101418"
printf '{ "background": ' >"$palette"
wait_for "invalid palette degrades" bash -c "qs ipc --pid $qs_pid call theme status | grep -q '^degraded (palette: fallback)'"
expect "fallback surface target" "$(ipc theme targetColor surface)" "#16161C"
jq 'del(.color7)' <<<'{"background":"#202121"}' >"$palette"
wait_for "incomplete palette degrades" bash -c "qs ipc --pid $qs_pid call theme status | grep -q '^degraded'"
rm -f "$palette"
wait_for "removed palette returns to fallback" theme_status_is "ready (palette: fallback)"

section "palette transitions"
write_palette "#202121"
wait_for "settled on first palette" theme_is surface "#202121"
write_palette "#0A3050"
check "transition shows intermediate colours" intermediate_seen "#202121" "#0a3050"
wait_for "transition ends on target" theme_is surface "#0a3050"
# Held colours stay as they are until released, then blend to the palette.
expect "hold" "$(ipc theme hold)" "ok"
write_palette "#202121"
wait_for "held: palette taken" bash -c "[[ \"\$(qs ipc --pid $qs_pid call theme targetColor surface)\" == '#202121' ]]"
sleep 1.2
expect "held: colours unchanged" "$(ipc theme get surface)" "#0a3050"
expect "release" "$(ipc theme release)" "ok"
check "released: blends" intermediate_seen "#0a3050" "#202121"
wait_for "released: reaches the palette" theme_is surface "#202121"
write_palette "#0A3050"
wait_for "back to the second palette" theme_is surface "#0a3050"
# A new wallpaper from the selector (reveal): the bars go away, come back with
# the old colours and the new ones are swept in at once, not blended.
expect "reveal" "$(ipc theme reveal)" "ok"
expect "reveal: bars away" "$(ipc theme revealStage)" "away"
write_palette "#202121"
wait_for "reveal: palette taken" bash -c "[[ \"\$(qs ipc --pid $qs_pid call theme targetColor surface)\" == '#202121' ]]"
expect "reveal: colours unchanged" "$(ipc theme get surface)" "#0a3050"
expect "reveal: release" "$(ipc theme release)" "ok"
expect "reveal: bars entering" "$(ipc theme revealStage)" "entering"
expect "reveal: old colours while entering" "$(ipc theme get surface)" "#0a3050"
wait_for "reveal: sweeping" bash -c "[[ \"\$(qs ipc --pid $qs_pid call theme revealStage)\" == sweeping ]]"
expect "reveal: new colours at once" "$(ipc theme get surface)" "#202121"
wait_for "reveal: done" bash -c "[[ -z \"\$(qs ipc --pid $qs_pid call theme revealStage)\" ]]"
write_palette "#0A3050"
wait_for "back to the second palette again" theme_is surface "#0a3050"
expect "reduced motion on" "$(ipc config set accessibility.reducedMotion true)" "ok"
wait_for "durations are 0" theme_is durationSlow "0"
# Nothing moves with reduced motion: reveal only holds the colours.
expect "reduced: reveal" "$(ipc theme reveal)" "ok"
expect "reduced: bars stay" "$(ipc theme revealStage)" ""
expect "reduced: release" "$(ipc theme release)" "ok"
# Reduced motion keeps a short colour fade (P5-005); animations off has none.
write_palette "#202121"
wait_for "reduced-motion change applied" theme_is surface "#202121"
expect "animations off" "$(ipc config set accessibility.animations false)" "ok"
write_palette "#0A3050"
check "no intermediate colours with animations off" no_intermediate "#202121" "#0a3050"
wait_for "animations-off change applied" theme_is surface "#0a3050"
expect "animations on" "$(ipc config set accessibility.animations true)" "ok"
expect "reduced motion off" "$(ipc config set accessibility.reducedMotion false)" "ok"
rm -f "$palette"
wait_for "back to fallback" theme_status_is "ready (palette: fallback)"

section "external config edit propagates"
wait_for "settings were persisted" test -s "$cfg"
printf '{ "version": 1, "accessibility": { "reducedMotion": true } }\n' >"$cfg"
wait_for "durations follow edited file" theme_is durationFast "0"

finish
