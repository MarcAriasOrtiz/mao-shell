#!/usr/bin/env bash
# Integration test for the blur behind mao-shell's surfaces
# (LayerBlurService), headless, with a fake hyprctl that logs what it is
# given, so the user's Hyprland is never touched:
# - the rules of mao-shell's own namespaces are applied at start;
# - the frame's plain namespace (blur off) has no rule;
# - a Hyprland that refuses them does not stop the shell.

set -euo pipefail

TEST_NAME="layer-blur"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

mkdir -p "$tmp/bin"
: >"$tmp/hyprctl.log"
cat >"$tmp/bin/hyprctl" <<SH
#!/bin/sh
printf '%s\n' "\$*" >>"$tmp/hyprctl.log"
[ "\$1" = eval ] && { [ -e "$tmp/refuse" ] && echo "error: no" || echo ok; exit 0; }
exit 1
SH
chmod +x "$tmp/bin/hyprctl"
hyprctl_state="$tmp/rules-state.json"

start_shell PATH="$tmp/bin:$PATH" MAO_SHELL_WINDOW_RULES_STATE="$hyprctl_state"
wait_for "applied at start" grep -q "blur rules applied" "$log"
sent="$(grep 'layer_rule' "$tmp/hyprctl.log")"
expect "in one call" "$(wc -l <<<"$sent")" "1"
for name in frame overlay panel scrim; do
    check "$name" grep -q "match = { namespace = \"mao-shell-$name\" }, blur = true" <<<"$sent"
done
check "nothing for the plain frame" bash -c "! grep -q mao-shell-plain <<<'$sent'"

section "refused"
stop_shell
touch "$tmp/refuse"
start_shell PATH="$tmp/bin:$PATH" MAO_SHELL_WINDOW_RULES_STATE="$hyprctl_state"
wait_for "said so" grep -q "the blur rules could not be applied" "$log"
wait_for "the shell goes on" qs ipc --pid "$qs_pid" call config get language

finish
