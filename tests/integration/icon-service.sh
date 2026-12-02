#!/usr/bin/env bash
# Integration test for services/theme/IconService.qml (P4-002): the user's icons
# replace the base ones, and the base ones can always be restored without
# deleting the user's files.

set -euo pipefail

TEST_NAME="icon-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

icons="$tmp/mao-shell/icons"
base="file://$repo_root/assets/icons"
svg='<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="M0 0h9"/></svg>'
source_is() { [[ "$(ipc icons source "$1")" == "$2" ]]; }
is_custom() { [[ "$(ipc icons source "$1")" == "file://$icons/$1.svg"* ]]; }
custom_is() { [[ "$(ipc icons list | jq -c .custom)" == "$1" ]]; }
answers() { ipc icons list; }

base_sum() { find "$repo_root/assets/icons" -type f -exec sha256sum {} + | sort; }
base_before="$(base_sum)"

section "no user icons"
start_shell
wait_for "service answers" answers
expect "base icon" "$(ipc icons source volume)" "$base/volume.svg"
expect "no custom icons" "$(ipc icons list)" '{"custom":[],"base":[],"enabled":true}'
check "directory not created" test ! -e "$icons"
mkdir -p "$icons"
printf '%s' "$svg" >"$icons/volume.svg"
ipc icons reload
wait_for "new directory found on reload" is_custom volume

section "live changes"
printf '%s' "$svg" >"$icons/bell.svg"
wait_for "added icon" is_custom bell
before="$(ipc icons source bell)"
edited() { [[ "$(ipc icons source bell)" != "$before" ]]; }
printf '%s ' "$svg" >"$icons/bell.svg"
wait_for "edited icon reloads" edited
expect "others keep the base icon" "$(ipc icons source mic)" "$base/mic.svg"
rm "$icons/bell.svg"
wait_for "removed icon returns to the base" source_is bell "$base/bell.svg"

section "refused files"
printf 'not svg' >"$icons/mic.svg"
wait_for "warning logged" grep -q "ignoring mic.svg: not an SVG file" "$log"
expect "base icon used" "$(ipc icons source mic)" "$base/mic.svg"
printf '<svg><image href="file:///etc/hostname"/></svg>' >"$icons/cpu.svg"
wait_for "external reference refused" grep -q "ignoring cpu.svg: refers to other files" "$log"
printf '%s' "$svg" >"$icons/mic.svg"
wait_for "repaired file is used" is_custom mic

section "back to the base icons"
expect "reset one" "$(ipc icons reset volume)" "ok"
expect "base icon" "$(ipc icons source volume)" "$base/volume.svg"
check "another stays custom" is_custom mic
check "the user's file is kept" test -f "$icons/volume.svg"
wait_for "persisted" jq -e '.icons.base == ["volume"]' "$cfg"
expect "restore one" "$(ipc icons restore volume)" "ok"
check "custom again" is_custom volume
expect "invalid name refused" "$(ipc icons reset ../x)" "invalid icon name"
expect "reset all" "$(ipc icons resetAll true)" "ok"
expect "base icon" "$(ipc icons source mic)" "$base/mic.svg"
wait_for "persisted" jq -e '.icons.custom == false' "$cfg"
expect "user icons again" "$(ipc icons resetAll false)" "ok"
check "custom again" is_custom mic
check "files kept" test -f "$icons/mic.svg" -a -f "$icons/volume.svg"

section "restart"
ipc icons reset volume >/dev/null
wait_for "persisted" jq -e '.icons.base == ["volume"]' "$cfg"
stop_shell
start_shell
wait_for "choice kept" custom_is '["mic","volume"]'
expect "still the base icon" "$(ipc icons source volume)" "$base/volume.svg"
check "still custom" is_custom mic
expect "base icons unchanged" "$(base_sum)" "$base_before"

finish
