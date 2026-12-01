#!/usr/bin/env bash
# Integration test for services/network/NetworkService.qml (P3-007), on a
# private system bus (lib/dbus.sh) with a fake NetworkManager
# (lib/fake_networkmanager.py): the user's NetworkManager is never seen and
# their connections are never touched.
#
# - without NetworkManager the status is "unavailable";
# - connectivity, devices, the primary connection and the Wi-Fi state are
#   exposed and follow changes live;
# - interface, profile and network names are not logged.

set -euo pipefail

TEST_NAME="network-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
# shellcheck source=tests/integration/lib/dbus.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/dbus.sh"

nm_fd="" nm_pid=""

start_nm() {
    mkfifo "$tmp/nm.in"
    python3 "$repo_root/tests/integration/lib/fake_networkmanager.py" <"$tmp/nm.in" >"$tmp/nm.out" 2>&1 &
    nm_pid=$!
    exec {nm_fd}>"$tmp/nm.in"
    wait_for "fake NetworkManager on the bus" grep -q "owned org.freedesktop.NetworkManager" "$tmp/nm.out"
}

# nm COMMAND: sends a command to the fake NetworkManager and waits for it.
nm() {
    local before
    before="$(grep -c '^done' "$tmp/nm.out" || true)"
    echo "$1" >&"$nm_fd"
    for _ in $(seq 1 50); do
        [[ "$(grep -c '^done' "$tmp/nm.out" || true)" -gt "$before" ]] && return 0
        sleep 0.1
    done
    fail "fake NetworkManager did not handle: $1"
}

stop_nm() {
    [[ -n "$nm_pid" ]] || return 0
    echo quit >&"$nm_fd" || true
    exec {nm_fd}>&-
    for _ in $(seq 1 50); do kill -0 "$nm_pid" 2>/dev/null || break; sleep 0.1; done
    kill -TERM "$nm_pid" 2>/dev/null || true
    wait "$nm_pid" 2>/dev/null || true
    nm_pid=""
}

trap 'stop_nm; stop_shell; stop_private_bus; cleanup' EXIT

snap() { ipc network snapshot | jq -c "$1"; }
is() { [[ "$(snap "$1")" == "$2" ]]; }

if ! python3 -c 'import gi; gi.require_version("Gio", "2.0")' 2>/dev/null; then
    echo "$TEST_NAME: python-gobject is not installed" >&2
    exit 1
fi

# The user's NetworkManager state, read-only, to check it is untouched.
user_nm() { env -u DBUS_SYSTEM_BUS_ADDRESS nmcli -t -f DEVICE,STATE,CONNECTION device 2>/dev/null || true; }
user_nm_before="$(user_nm)"

start_private_system_bus

section "without NetworkManager"
start_shell
wait_for "service answers" is .status '"unavailable"'
expect "connectivity unknown" "$(snap .connectivity)" '"unknown"'
expect "no primary connection" "$(snap .primary)" "null"
expect "no devices" "$(snap .devices)" "[]"
expect "no Wi-Fi" "$(snap .wifi)" "null"
check "warning logged" grep -q "mao.services.network: NetworkManager is not available" "$log"
stop_shell

section "NetworkManager without devices"
start_nm
start_shell
wait_for "ready" is .status '"ready"'
wait_for "connectivity none" is .connectivity '"none"'
expect "no primary connection" "$(snap .primary)" "null"
expect "no Wi-Fi" "$(snap .wifi)" "null"
nm "connectivity 4"
wait_for "connectivity follows (full)" is .connectivity '"full"'

section "wired"
nm "wired eth0 Office LAN"
wait_for "wired device listed" is '.devices' '[{"name":"eth0","type":"wired","state":"connected","connected":true}]'
wait_for "primary is wired, named after its profile" is .primary '{"type":"wired","device":"eth0","name":"Office LAN","signal":null,"linkSpeed":1000,"ipv4":null,"ipv6":null}'

section "Wi-Fi"
nm "wifi wlan0"
wait_for "Wi-Fi device, disconnected" is .wifi '{"device":"wlan0","enabled":true,"hardwareEnabled":true,"state":"disconnected","connected":false,"network":"","signal":null}'
nm "ap wlan0 HomeNet 70"
nm "join wlan0 HomeNet"
wait_for "Wi-Fi connected with SSID and signal" is '.wifi | [.connected, .network, .signal]' '[true,"HomeNet",70]'
expect "wired stays primary over Wi-Fi" "$(snap .primary.type)" '"wired"'
nm "strength HomeNet 40"
wait_for "signal follows" is .wifi.signal 40
nm "wired-state eth0 down"
wait_for "wired disconnected" is '.devices[] | select(.name == "eth0") | .state' '"disconnected"'
wait_for "primary falls back to Wi-Fi" is .primary '{"type":"wifi","device":"wlan0","name":"HomeNet","signal":40,"linkSpeed":null,"ipv4":null,"ipv6":null}'
nm "wireless false"
wait_for "Wi-Fi switch follows" is .wifi.enabled false
nm "leave wlan0"
wait_for "Wi-Fi disconnected" is '.wifi | [.connected, .network, .signal]' '[false,"",null]'
expect "no primary connection" "$(snap .primary)" "null"
nm "remove wlan0"
wait_for "Wi-Fi device removed" is .wifi "null"
nm "wired-state eth0 up"
wait_for "wired back as primary" is '.primary | [.type, .name]' '["wired","Wired connection 1"]'

section "NetworkManager stops"
stop_nm
wait_for "devices disappear" is .devices "[]"
expect "no primary connection" "$(snap .primary)" "null"

section "isolation"
check "names are not logged" bash -c "! grep -qE 'Office LAN|HomeNet|Wired connection|eth0|wlan0' '$log'"
check "fake NetworkManager refuses to run without the private-bus marker" bash -c "! env -u MAO_SHELL_TEST_PRIVATE_BUS python3 '$repo_root/tests/integration/lib/fake_networkmanager.py' </dev/null"
expect "the user's NetworkManager state is unchanged" "$(user_nm)" "$user_nm_before"

stop_shell
finish
