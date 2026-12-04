#!/usr/bin/env bash
# Integration test for services/hyprland/BindService.qml (P4-029), headless.
# The shell runs with a PATH that holds only qs, sh, cat and a fake hyprctl
# that prints a bind list from a file, and with MAO_SHELL_HYPR_CONFIG pointing
# at a temporary Lua configuration, so the user's Hyprland is never asked and
# their configuration is never read.
#
# - the keys of mao-shell's shortcuts are found through require() and
#   confirmed against the live binds; conflicts are reported;
# - a conf-style bind list names the shortcut itself, without reading files;
# - an unreadable bind list, a missing configuration file and a missing
#   hyprctl are told apart, and nothing is written to the configuration.

set -euo pipefail

TEST_NAME="bind-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

bin="$tmp/bin" hypr="$tmp/hypr" binds="$tmp/binds.json"
mkdir -p "$bin" "$hypr/configs"
for tool in qs sh cat; do ln -s "$(command -v "$tool")" "$bin/$tool"; done
cat >"$bin/hyprctl" <<EOS
#!/bin/sh
[ "\$1 \$2" = "binds -j" ] || exit 2
cat "$binds"
EOS
chmod +x "$bin/hyprctl"

cat >"$hypr/hyprland.lua" <<'EOS'
local mainMod = "SUPER" -- main key
require("configs.keybindings")
require("configs.missing")
EOS
cat >"$hypr/configs/keybindings.lua" <<'EOS'
local mainMod = "SUPER"
hl.bind(mainMod .. " + ALT + D", hl.dsp.global("mao-shell:dashboard"))
hl.bind(mainMod .. " + C", hl.dsp.global("mao-shell:panel-clock"))
-- hl.bind("SUPER + X", hl.dsp.global("mao-shell:power-menu"))
hl.bind("SUPER + W", hl.dsp.global("mao-shell:settings"))
EOS
lua_binds='[
 {"modmask": 72, "key": "D", "dispatcher": "HL.Dispatcher(global)", "arg": "40", "submap": ""},
 {"modmask": 64, "key": "C", "dispatcher": "HL.Dispatcher(close)", "arg": "10", "submap": ""},
 {"modmask": 64, "key": "C", "dispatcher": "HL.Dispatcher(global)", "arg": "12", "submap": ""},
 {"modmask": 64, "key": "Q", "dispatcher": "HL.Dispatcher(exec_cmd)", "arg": "7", "submap": ""}
]'
echo "$lua_binds" >"$binds"
sums() { find "$hypr" -type f -exec md5sum {} + | sort; }
before="$(sums)"

shell() { start_shell PATH="$bin" MAO_SHELL_HYPR_CONFIG="$hypr/hyprland.lua"; }
snap() { ipc binds snapshot | jq -c "$1"; }
is() { [[ "$(snap "$1")" == "$2" ]]; }
row() { snap ".shortcuts[] | select(.name == \"$1\") | [.combos, .state]"; }

section "Lua configuration"
shell
wait_for "nothing read before it is asked" is .status '"idle"'
expect "refresh" "$(ipc binds refresh)" "ok"
wait_for "ready" is .status '"ready"'
expect "files read through require" "$(snap '.files | map(sub(".*/hypr/"; ""))')" '["hyprland.lua","configs/keybindings.lua"]'
expect "a missing required file is reported" "$(snap '.configError | test("missing.lua")')" "true"
expect "bound" "$(row dashboard)" '[["SUPER + ALT + D"],"bound"]'
expect "conflict" "$(row panel-clock)" '[["SUPER + C"],"conflict"]'
expect "in the file but not live" "$(row settings)" '[["SUPER + W"],"inactive"]'
expect "commented out" "$(row power-menu)" '[[],"unbound"]'
expect "conflicts" "$(snap .conflicts)" '[{"combo":"SUPER + C","submap":"","dispatchers":["close","global"]}]'
expect "every live bind" "$(snap .binds)" "4"

section "conf configuration"
echo '[{"modmask": 65, "key": "s", "dispatcher": "global", "arg": "mao-shell:launcher", "submap": ""}]' >"$binds"
ipc binds refresh >/dev/null
wait_for "read again" is '[.status, .binds]' '["ready",1]'
expect "named in the live bind" "$(row launcher)" '[["SUPER + SHIFT + S"],"bound"]'
expect "no files read" "$(snap .files)" "[]"

section "failures"
echo "not json" >"$binds"
ipc binds refresh >/dev/null
wait_for "unreadable bind list" is .status '"error"'
stop_shell
rm "$bin/hyprctl"
shell
wait_for "restarted" is .status '"idle"'
ipc binds refresh >/dev/null
wait_for "no hyprctl" is .status '"unavailable"'
expect "configuration unchanged" "$(sums)" "$before"
check "no Hyprland bind was written" test "$(sums)" = "$before"

finish
