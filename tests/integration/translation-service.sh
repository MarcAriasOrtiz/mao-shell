#!/usr/bin/env bash
# Integration test for services/config/TranslationService.qml (P4-001): language
# detection, override, missing keys, and missing or invalid files.

set -euo pipefail

TEST_NAME="translation-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

tr_is() { [[ "$(ipc translation tr "$1")" == "$2" ]]; }
status_starts() { [[ "$(ipc translation status)" == "$1"* ]]; }
# Only LANG decides the system language in this test.
unset LC_ALL LC_MESSAGES LC_TIME LC_NUMERIC LC_CTYPE LC_COLLATE LC_MONETARY LC_MEASUREMENT LANGUAGE
# start LANG [NAME=value...]
start() { local lang="$1"; shift; start_shell LANG="$lang" "$@"; }

section "shipped files"
check "both languages have the same keys" diff <(jq -r 'keys[]' "$repo_root/translations/es.json") <(jq -r 'keys[]' "$repo_root/translations/en.json")
check "both languages have the same placeholders" diff \
    <(jq -c 'map_values([scan("\\{[A-Za-z0-9]+\\}")] | sort) | to_entries | sort_by(.key)' "$repo_root/translations/es.json") \
    <(jq -c 'map_values([scan("\\{[A-Za-z0-9]+\\}")] | sort) | to_entries | sort_by(.key)' "$repo_root/translations/en.json")
# Every literal key used in the code exists.
while IFS= read -r key; do
    # shellcheck disable=SC2016  # $k is a jq variable
    check "key $key exists" jq -e --arg k "$key" 'has($k)' "$repo_root/translations/es.json"
done < <(grep -rhoE --include='*.qml' 'TranslationService\.tr\([^)]*' "$repo_root/modules" "$repo_root/components" | grep -oE '"[a-z][A-Za-z]*\.[A-Za-z.]+"' | tr -d '"' | sort -u)

section "system language"
start es_ES.UTF-8
wait_for "Spanish" status_starts "ready (es, es_ES)"
expect "text" "$(ipc translation tr workspaces.label)" "Espacios de trabajo"
expect "date" "$(ipc translation date 2026-12-02T12:00:00)" "miércoles, 2 de diciembre de 2026"
expect "missing key shows the key" "$(ipc translation tr no.such)" "no.such"
ipc translation tr no.such >/dev/null
expect "missing key logged once" "$(grep -c 'missing text "no.such"' "$log")" "1"

section "live override"
expect "set en" "$(ipc config set language '"en"')" "ok"
wait_for "text follows" tr_is workspaces.label "Workspaces"
expect "date follows" "$(ipc translation date 2026-12-02T12:00:00)" "Wednesday, December 2, 2026"
wait_for "persisted" grep -q '"language": "en"' "$cfg"
expect "set an unknown language" "$(ipc config set language '"xx"')" "ok"
wait_for "system language used, degraded" status_starts "degraded (es"
check "warning logged" grep -q 'unsupported language "xx"' "$log"
ipc config set language '"auto"' >/dev/null
wait_for "ready again" status_starts "ready (es"
wait_for "auto persisted" grep -q '"language": "auto"' "$cfg"
stop_shell

section "other system languages"
start en_GB.UTF-8
wait_for "English with its region" status_starts "ready (en, en_GB)"
stop_shell
start fr_FR.UTF-8
wait_for "unsupported language falls back to Spanish" status_starts "ready (es, es_ES)"
stop_shell
start C
wait_for "C locale falls back to Spanish" status_starts "ready (es, es_ES)"
stop_shell

section "broken files"
mkdir -p "$tmp/tr"
printf '{"a.only": "solo", "a.both": "es", "a.bad": 1}' >"$tmp/tr/es.json"
printf '{"a.both": "en"}' >"$tmp/tr/en.json"
start en_US.UTF-8 MAO_SHELL_DEV_TRANSLATIONS_DIR="$tmp/tr"
wait_for "non-text entry degrades" status_starts "degraded (en"
expect "current language first" "$(ipc translation tr a.both)" "en"
expect "missing key falls back to Spanish" "$(ipc translation tr a.only)" "solo"
check "fallback logged" grep -q 'missing text "a.only" in en' "$log"
printf '{' >"$tmp/tr/en.json"
wait_for "invalid file falls back to Spanish" tr_is a.both "es"
printf '{"a.both": "fixed"}' >"$tmp/tr/en.json"
wait_for "repaired file is picked up" tr_is a.both "fixed"
stop_shell
rm "$tmp/tr/en.json" "$tmp/tr/es.json"
start en_US.UTF-8 MAO_SHELL_DEV_TRANSLATIONS_DIR="$tmp/tr"
wait_for "missing files degrade" status_starts "degraded (en"
expect "the key is shown" "$(ipc translation tr a.both)" "a.both"
check "other services work" test "$(ipc config status)" = ready

finish
