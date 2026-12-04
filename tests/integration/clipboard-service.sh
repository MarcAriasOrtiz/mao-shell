#!/usr/bin/env bash
# Integration test for services/clipboard/ClipboardService.qml (P4-024),
# headless, with the real cliphist on a temporary database
# (MAO_SHELL_CLIPHIST_DB) and fake wl-copy and wl-paste, so the user's
# history and clipboard are never read or changed.
#
# - the history is listed, filtered and previewed (text and image);
# - copy again sends the exact contents through a pipe, not a command line;
# - delete one; clear never happens without a confirmation;
# - no contents in the log; no watcher without a Wayland display;
#
# Single-quoted $(...) below is meant literally: it is the hostile content.
# shellcheck disable=SC2016
# - without cliphist the service is unavailable.

set -euo pipefail

TEST_NAME="clipboard-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

command -v cliphist >/dev/null || { echo "clipboard-service: cliphist not installed, skipped"; exit 0; }
bin="$tmp/bin" db="$tmp/clip.db" copied="$tmp/copied" previews="$tmp/previews"
mkdir -p "$bin"
for tool in qs sh cliphist printf rm mkdir cat; do ln -s "$(command -v "$tool")" "$bin/$tool"; done
printf '#!/bin/sh\ncat >"%s"\n' "$copied" >"$bin/wl-copy"
printf '#!/bin/sh\nexit 1\n' >"$bin/wl-paste"
chmod +x "$bin/wl-copy" "$bin/wl-paste"

secret='línea uno $(touch PWNED); `id`'
printf '%s\nlínea dos' "$secret" | cliphist -db-path "$db" store
printf 'café con leche' | cliphist -db-path "$db" store
png="$(find /usr/share/icons -name '*.png' -size -20k -print -quit 2>/dev/null)"
[[ -n "$png" ]] || { echo "clipboard-service: no PNG to test with, skipped"; exit 0; }
cp "$png" "$tmp/icon.png"
cliphist -db-path "$db" store <"$tmp/icon.png"
printf 'para borrar' | cliphist -db-path "$db" store

start_shell PATH="$bin" MAO_SHELL_CLIPHIST_DB="$db" MAO_SHELL_CLIPBOARD_PREVIEW_DIR="$previews"
st() { ipc clipboard status | jq -c "$1"; }
items() { ipc clipboard items | jq -c "$1"; }
id_of() { ipc clipboard items | jq -r --arg t "$1" '.[] | select(.text | startswith($t)) | .id'; }
wait_for "ready" bash -c "[[ \$(qs ipc --pid $qs_pid call clipboard status 2>/dev/null | jq -r .status) == ready ]]"

section "history"
expect "refresh" "$(ipc clipboard refresh)" "ok"
wait_for "listed" bash -c "[[ \$(qs ipc --pid $qs_pid call clipboard items | jq length) == 4 ]]"
expect "newest first, text and image" "$(items '[.[] | if .image then "image" else .text end]')" \
    '["para borrar","image","café con leche","línea uno $(touch PWNED); `id` línea dos"]'
expect "no watcher without a display" "$(st .recorder)" '"none"'

section "preview"
cafe="$(id_of café)"
ipc clipboard preview "$cafe" >/dev/null
wait_for "text preview" bash -c "[[ \$(qs ipc --pid $qs_pid call clipboard previewState | jq -r .text) == 'café con leche' ]]"
image="$(ipc clipboard items | jq -r '.[] | select(.image) | .id')"
ipc clipboard preview "$image" >/dev/null
wait_for "image preview file" test -s "$previews/preview-$image"
expect "only the user can read it" "$(stat -c %a "$previews/preview-$image")" "600"

section "copy again"
first="$(id_of línea)"
expect "copy" "$(ipc clipboard copy "$first")" "ok"
wait_for "copied" test -s "$copied"
expect "exact contents through the pipe" "$(cat "$copied")" "$secret
línea dos"
check "nothing ran" test ! -e "$tmp/PWNED" -a ! -e PWNED
expect "an unknown id" "$(ipc clipboard copy 999)" "clipboard.error.notFound"
expect "a hostile id" "$(ipc clipboard copy '1; rm x')" "clipboard.error.notFound"

section "delete and clear"
expect "delete one" "$(ipc clipboard remove "$(id_of para)")" "ok"
wait_for "deleted" bash -c "[[ \$(qs ipc --pid $qs_pid call clipboard items | jq length) == 3 ]]"
# Clearing needs the confirmation dialog, which needs a monitor: headless it
# is refused, and nothing is cleared. A confirmation cannot be accepted over
# IPC either (as for the session actions), so accepting it is checked by hand
# in a nested session.
expect "clear without a confirmation" "$(ipc clipboard clear)" "clipboard.error.confirm"
sleep 1
expect "nothing cleared" "$(cliphist -db-path "$db" list | wc -l)" "3"

section "privacy"
check "no contents in the log" bash -c "! grep -q -e 'café' -e 'PWNED' -e 'para borrar' '$log'"
stop_shell

section "without cliphist"
rm "$bin/cliphist"
start_shell PATH="$bin" MAO_SHELL_CLIPHIST_DB="$db"
wait_for "unavailable" bash -c "[[ \$(qs ipc --pid $qs_pid call clipboard status 2>/dev/null | jq -r .status) == unavailable ]]"
expect "refresh refused" "$(ipc clipboard refresh)" "unavailable"

finish
