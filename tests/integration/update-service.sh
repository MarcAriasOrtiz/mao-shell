#!/usr/bin/env bash
# Integration test for services/updates/UpdateService.qml (P3-010). The shell
# runs with a PATH that holds only qs, sh and fake checkupdates/yay
# (lib/fake-update-tool), so the real tools are never run and nothing is
# downloaded or installed.
#
# - both sources are counted without double counting, and the result is cached;
# - a restart reads the cache and does not check again before it is due;
# - a failed check keeps the last valid result and is retried sooner;
# - an update made elsewhere (pacman's log changes) is followed by a check;
# - the terminal runs yay, or pacman without it, and a missing terminal is reported;
# - "no updates", failures and missing tools are told apart.

set -euo pipefail

TEST_NAME="update-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"

trap 'stop_shell; cleanup' EXIT

fakes="$tmp/fakes" bin="$tmp/bin" cache="$tmp/cache/mao-shell/updates.json"
mkdir -p "$fakes" "$bin"
for tool in qs sh; do ln -s "$(command -v "$tool")" "$bin/$tool"; done
install_tool() { ln -sf "$repo_root/tests/integration/lib/fake-update-tool" "$bin/$1"; }
remove_tool() { rm -f "$bin/$1"; }
install_tool checkupdates
install_tool yay
mode() { echo "$2" >"$fakes/$1.mode"; }
calls() { wc -l <"$fakes/$1.calls" 2>/dev/null || echo 0; }

printf '%s\n' "linux 6.1-1 -> 6.2-1" "mesa 1:25.0-1 -> 1:25.1-1" "shared-pkg 1-1 -> 2-1" "garbage line" >"$fakes/checkupdates.list"
printf '%s\n' ":: Searching AUR for updates..." "brave-bin 1:1.0-1 -> 1:1.1-1 [7d4h]" "shared-pkg 1-1 -> 2-1 [45m]" >"$fakes/yay.list"
mode checkupdates updates
mode yay updates

user_cache="${XDG_CACHE_HOME:-$HOME/.cache}/mao-shell/updates.json"
user_cache_before="$(stat -c %Y "$user_cache" 2>/dev/null || echo none)"

shell() { start_shell PATH="$bin" TERMINAL="$bin/myterm" MAO_SHELL_PACMAN_LOG="$tmp/pacman.log" MAO_SHELL_TEST_FAKE_DIR="$fakes"; }
echo start >"$tmp/pacman.log"
# A terminal that runs its command ("-e" first) and keeps the output.
cat >"$bin/myterm" <<EOF
#!/bin/sh
shift
"\$@" </dev/null >"$fakes/terminal.out" 2>&1
EOF
chmod +x "$bin/myterm"
snap() { ipc updates snapshot | jq -c "$1"; }
is() { [[ "$(snap "$1")" == "$2" ]]; }
checked() { [[ "$(snap .lastCheck)" != "0" && "$(snap .checking)" == "false" ]]; }

section "first check"
shell
wait_for "ready" is .status '"ready"'
expect "nothing checked yet" "$(snap '[.official.status, .aur.status, .count]')" '["unknown","unknown",0]'
wait_for "due check runs after the startup delay" checked
expect "official parsed, garbage ignored" "$(snap '[.official.status, .official.count]')" '["ok",3]'
expect "AUR parsed with ages" "$(snap '[.aur.packages[] | [.name, .ageHours]]')" '[["brave-bin",172],["shared-pkg",0]]'
expect "no double counting" "$(snap .count)" "4"
expect "official packages have no age" "$(snap '[.official.packages[].ageHours] | unique')" "[null]"
expect "next check in three hours" "$(snap '(.nextCheck - .lastCheck) / 3600000')" "3"
expect "yay asked for AUR updates only" "$(cat "$fakes/yay.calls")" "-Qua --color never"
check "cache written" test -f "$cache"
wait_for "cache content" bash -c "[[ \$(jq -c '[.version, .failures, .official.status, (.official.packages | length), (.aur.packages | length)]' '$cache') == '[1,0,\"ok\",3,2]' ]]"
stop_shell

section "restart within the interval"
shell
wait_for "ready from the cache" is '[.status, .count]' '["ready",4]'
sleep 6
expect "no new check before it is due" "$(calls checkupdates)/$(calls yay)" "1/1"
stop_shell

section "failed check"
shell
wait_for "ready" is .status '"ready"'
mode checkupdates fail
expect "manual check" "$(ipc updates check)" "started"
wait_for "official failed" is .official.status '"failed"'
wait_for "check finished" is .checking false
expect "last valid official result kept" "$(snap .official.count)" "3"
expect "AUR still ok" "$(snap .aur.status)" '"ok"'
expect "failure flagged" "$(snap .checkFailed)" "true"
expect "retried in 15 minutes" "$(snap '(.nextCheck - .lastCheck) / 60000')" "15"
check "failure logged" grep -q "mao.services.updates: official check failed: exit 1" "$log"
cached() { [[ "$(jq -c "$1" "$cache")" == "$2" ]]; }
wait_for "failure cached" cached '[.failures, .official.status]' '[1,"failed"]'
mode yay fail
ipc updates check >/dev/null
wait_for "AUR failure with stderr" is .aur.status '"failed"'
wait_for "check finished" is .checking false
expect "second failure retried in 30 minutes" "$(snap '(.nextCheck - .lastCheck) / 60000')" "30"

section "no updates"
mode checkupdates none
mode yay none
ipc updates check >/dev/null
wait_for "both ok with nothing pending" is '[.official.status, .aur.status, .count, .checkFailed]' '["ok","ok",0,false]'
wait_for "check finished" is .checking false
expect "back to three hours" "$(snap '(.nextCheck - .lastCheck) / 3600000')" "3"

section "overlapping checks"
mode checkupdates slow
mode yay none
expect "check starts" "$(ipc updates check)" "started"
expect "second check refused while running" "$(ipc updates check)" "error: a check is already running"
wait_for "slow check finishes" is '[.checking, .official.count]' '[false,3]'
stop_shell

section "missing tools"
remove_tool yay
mode checkupdates updates
shell
wait_for "ready" is .status '"ready"'
ipc updates check >/dev/null
wait_for "AUR unavailable without yay" is '[.aur.status, .official.status]' '["unavailable","ok"]'
wait_for "check finished" is .checking false
expect "unavailable is not a failure" "$(snap .checkFailed)" "false"
install_tool yay
mode yay updates
ipc updates check >/dev/null
wait_for "yay found again once installed" is .aur.status '"ok"'
wait_for "check finished" is .checking false
remove_tool yay
remove_tool checkupdates
ipc updates check >/dev/null
wait_for "unavailable without both tools" is .status '"unavailable"'
stop_shell

section "terminal"
shell
wait_for "ready from the cache" is .checking false
install_tool checkupdates
install_tool yay
install_tool sudo
wait_for "terminal found" bash -c "qs ipc --pid $qs_pid call applications status | grep -q myterm"
expect "opened" "$(ipc updates openTerminal)" "ok"
wait_for "yay asked to update, then it waits" grep -q "Pulsa Intro\|Press Enter" "$fakes/terminal.out"
expect "command" "$(head -1 "$fakes/terminal.out")" "fake update: yay -Syu"
remove_tool yay
rm "$fakes/terminal.out"
ipc updates openTerminal >/dev/null
wait_for "pacman without yay" grep -q "fake update: sudo pacman -Syu" "$fakes/terminal.out"
install_tool yay
ipc config set applications.terminal '"missing-terminal"' >/dev/null
no_terminal() { [[ "$(ipc updates openTerminal)" == "error: launcher.error.terminal" ]]; }
wait_for "a missing terminal is reported" no_terminal
ipc config set applications.terminal '"auto"' >/dev/null

section "update made elsewhere"
mode checkupdates none
mode yay none
ipc updates check >/dev/null
wait_for "checked" is .checking false
before="$(snap .lastCheck)"
echo "[ALPM] upgraded" >>"$tmp/pacman.log"
for _ in $(seq 200); do [[ "$(snap .lastCheck)" != "$before" ]] && break; sleep 0.1; done
check "checked again by itself" test "$(snap .lastCheck)" != "$before"
stop_shell

section "invalid cache"
install_tool checkupdates
install_tool yay
echo "not json" >"$cache"
shell
wait_for "ready" is .status '"ready"'
check "invalid cache reported" grep -q "mao.services.updates: ignoring invalid cache" "$log"
wait_for "fresh check after an invalid cache" checked
expect "cache rewritten" "$(jq -r .version "$cache")" "1"

section "isolation"
expect "the user's update cache is untouched" "$(stat -c %Y "$user_cache" 2>/dev/null || echo none)" "$user_cache_before"
check "fake tool refuses to run outside the test" bash -c "! env -u MAO_SHELL_TEST_FAKE_DIR '$repo_root/tests/integration/lib/fake-update-tool'"

stop_shell
finish
