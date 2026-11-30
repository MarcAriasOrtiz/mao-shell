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
expect "disable reduced motion" "$(ipc config set accessibility.reducedMotion false)" "ok"
wait_for "durations restored" theme_is durationNormal "220"

section "high contrast propagates"
normal_muted="$(theme_get textMuted)"
expect "enable high contrast" "$(ipc config set accessibility.highContrast true)" "ok"
wait_for "muted text equals text" bash -c "[[ \"\$(qs ipc --pid $qs_pid call theme get textMuted)\" == \"\$(qs ipc --pid $qs_pid call theme get text)\" ]]"
expect "opaque surfaces" "$(theme_get surfaceOpacity)" "1"
expect "blur disabled" "$(theme_get blurEnabled)" "false"
expect "disable high contrast" "$(ipc config set accessibility.highContrast false)" "ok"
wait_for "muted text restored" theme_is textMuted "$normal_muted"

section "external config edit propagates"
wait_for "settings were persisted" test -s "$cfg"
printf '{ "version": 1, "accessibility": { "reducedMotion": true } }\n' >"$cfg"
wait_for "durations follow edited file" theme_is durationFast "0"

finish
