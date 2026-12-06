#!/usr/bin/env bash
# Integration test for services/session/SessionService.qml, on a private system
# bus with a fake logind (lib/fake_logind.py) and without Hyprland: the user's
# session is never suspended, ended or rebooted.

set -euo pipefail

TEST_NAME="session-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
# shellcheck source=tests/integration/lib/dbus.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/dbus.sh"
# shellcheck source=tests/integration/lib/fakes.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/fakes.sh"

trap 'stop_fakes; stop_shell; stop_private_bus; cleanup' EXIT

s() { ipc session "$@"; }
is() { [[ "$(s status | jq -c "$1")" == "$2" ]]; }
called() { [[ "$(calls logind "$1")" == "$2" ]]; }
panel() { ipc panels status | jq -c '[.name, .dialog > 0]'; }
total() { grep -c '^call' "$tmp/logind.out" || true; }

section "without logind"
start_private_system_bus
start_shell MAO_SHELL_DEV_MODULE=tests/modules/SessionProbe.qml
wait_for "checked" is .status '"ready"'
expect "nothing offered" "$(s status | jq -c .available)" "[]"
expect "suspend refused" "$(s request suspend)" "error: refused"
stop_shell

start_fake logind fake_logind.py org.freedesktop.login1
start_shell MAO_SHELL_DEV_MODULE=tests/modules/SessionProbe.qml
section "with logind"
wait_for "power actions, no log out without Hyprland" is .available '["suspend","reboot","shutdown"]'
expect "log out refused" "$(s request logout)" "error: refused"
expect "unknown refused" "$(s request format)" "error: refused"

section "confirmation"
ipc panels open power-menu TEST-1 >/dev/null
expect "reboot asks" "$(s request reboot; panel)" 'ok
["power-menu",true]'
ipc panels back >/dev/null
expect "cancelled, menu stays" "$(panel)" '["power-menu",false]'
expect "shutdown asks" "$(s request shutdown; panel)" 'ok
["power-menu",true]'
ipc panels close >/dev/null
sleep 0.5
expect "closing cancels, nothing called" "$(total)" "0"
ipc panels open power-menu TEST-1 >/dev/null
s request reboot >/dev/null
expect "accepted" "$(ipc probe accept)" "ok"
wait_for "reboot called" called Reboot 1
panel_is() { [[ "$(panel)" == "$1" ]]; }
wait_for "menu closes" panel_is '["",false]'
ipc panels open power-menu TEST-1 >/dev/null
s request shutdown >/dev/null
ipc probe accept >/dev/null
wait_for "shutdown called" called PowerOff 1
expect "reboot not called again" "$(calls logind Reboot)" "1"

section "suspend"
expect "direct" "$(s request suspend)" "ok"
wait_for "suspend called" called Suspend 1

section "failures"
wait_for "idle" is .busy '""'
for kind in inhibited denied other; do
    fake logind "fail $kind"
    ipc panels open power-menu TEST-1 >/dev/null
    s request suspend >/dev/null
    key="$kind"; [[ $kind == other ]] && key=failed
    wait_for "$kind is reported" is .error "\"session.error.$key\""
    expect "menu stays" "$(panel)" '["power-menu",false]'
done
fake logind "fail none"
s request suspend >/dev/null
wait_for "works again, error cleared" is .error '""'

section "not allowed"
stop_shell
fake logind "can CanSuspend no"
fake logind "can CanReboot challenge"
fake logind "can CanPowerOff na"
start_shell
wait_for "only what logind allows" is .available '["reboot"]'
stop_shell

section "dry run"
before="$(total)"
fake logind "can CanSuspend yes"
start_shell MAO_SHELL_SESSION_DRY_RUN=1
wait_for "available" is .available '["suspend","reboot"]'
expect "accepted" "$(s request suspend)" "ok"
sleep 0.5
expect "logind not called" "$(total)" "$before"

finish
