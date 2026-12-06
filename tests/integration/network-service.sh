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
# shellcheck source=tests/integration/lib/fakes.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/fakes.sh"

trap 'stop_fakes; stop_shell; stop_private_bus; cleanup' EXIT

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
start_fake nm fake_networkmanager.py org.freedesktop.NetworkManager
start_shell
wait_for "ready" is .status '"ready"'
wait_for "connectivity none" is .connectivity '"none"'
expect "no primary connection" "$(snap .primary)" "null"
expect "no Wi-Fi" "$(snap .wifi)" "null"
fake nm "connectivity 4"
wait_for "connectivity follows (full)" is .connectivity '"full"'

section "wired"
fake nm "wired eth0 Office LAN"
wait_for "wired device listed" is '.devices' '[{"name":"eth0","type":"wired","state":"connected","connected":true}]'
wait_for "primary is wired, named after its profile" is .primary '{"type":"wired","device":"eth0","name":"Office LAN","signal":null,"linkSpeed":1000,"ipv4":null,"ipv6":null}'

section "Wi-Fi"
fake nm "wifi wlan0"
wait_for "Wi-Fi device, disconnected" is .wifi '{"device":"wlan0","enabled":true,"hardwareEnabled":true,"state":"disconnected","connected":false,"network":"","signal":null}'
fake nm "ap wlan0 HomeNet 70"
fake nm "join wlan0 HomeNet"
wait_for "Wi-Fi connected with SSID and signal" is '.wifi | [.connected, .network, .signal]' '[true,"HomeNet",70]'
expect "wired stays primary over Wi-Fi" "$(snap .primary.type)" '"wired"'
fake nm "strength HomeNet 40"
wait_for "signal follows" is .wifi.signal 40
fake nm "wired-state eth0 down"
wait_for "wired disconnected" is '.devices[] | select(.name == "eth0") | .state' '"disconnected"'
wait_for "primary falls back to Wi-Fi" is .primary '{"type":"wifi","device":"wlan0","name":"HomeNet","signal":40,"linkSpeed":null,"ipv4":null,"ipv6":null}'
fake nm "wireless false"
wait_for "Wi-Fi switch follows" is .wifi.enabled false
fake nm "leave wlan0"
wait_for "Wi-Fi disconnected" is '.wifi | [.connected, .network, .signal]' '[false,"",null]'
expect "no primary connection" "$(snap .primary)" "null"
fake nm "remove wlan0"
wait_for "Wi-Fi device removed" is .wifi "null"
fake nm "wired-state eth0 up"
wait_for "wired back as primary" is '.primary | [.type, .name]' '["wired","Wired connection 1"]'

section "Wi-Fi requests"
stop_shell
start_shell MAO_SHELL_DEV_MODULE=tests/modules/NetworkProbe.qml
wait_for "ready again" is .status '"ready"'
net() { printf '.wifiNetworks[] | select(.name == "%s") | %s' "$1" "$2"; }
expect "no request without Wi-Fi hardware" "$(ipc network setWifiEnabled true)" "no Wi-Fi device"
wait_for "probe ready" bash -c "[[ \$(qs ipc --pid $qs_pid call probe consume false true) == ok ]]"
fake nm "wireless true"
fake nm "wifi wlan1"
fake nm "ap wlan1 CafeNet 30 open"
fake nm "ap wlan1 HomeNet 70"
wait_for "networks listed, strongest first" is '[.wifiNetworks[] | [.name, .security, .known]]' '[["HomeNet","password",false],["CafeNet","open",false]]'
expect "short password refused" "$(ipc probe connectWifi HomeNet short)" "invalid password"
expect "unknown network refused" "$(ipc probe connectWifi Nope 12345678)" "no such network"
expect "nothing sent" "$(calls nm '.*ActivateConnection')" "0"
expect "wrong password sent" "$(ipc probe connectWifi HomeNet wrong-password-1)" "ok"
expect "second request refused meanwhile" "$(ipc probe connectWifi CafeNet '')" "another request is in progress"
wait_for "wrong password reported" is .failure '{"action":"connect","network":"HomeNet","reason":"password"}'
expect "not connected" "$(snap .wifi.connected)" "false"
expect "right password sent" "$(ipc probe connectWifi HomeNet correct-password)" "ok"
wait_for "connected" is '.wifi | [.connected, .network]' '[true,"HomeNet"]'
wait_for "request settled, failure cleared" is '[.request, .failure]' '[null,null]'
expect "disconnect" "$(ipc network disconnectWifi HomeNet)" "ok"
wait_for "disconnected, still saved" is "$(net HomeNet '[.connected, .known]')" '[false,true]'
wait_for "settled" is .request null
expect "saved network needs no password" "$(ipc probe connectWifi HomeNet '')" "ok"
wait_for "connected again" is .wifi.connected true
wait_for "settled" is .request null
expect "open network" "$(ipc probe connectWifi CafeNet '')" "ok"
wait_for "connected to the open network" is .wifi.network '"CafeNet"'
wait_for "settled" is .request null
expect "forget" "$(ipc probe forgetWifi HomeNet)" "ok"
wait_for "forgotten" is "$(net HomeNet .known)" false
wait_for "settled" is .request null
expect "Wi-Fi off" "$(ipc network setWifiEnabled false)" "ok"
wait_for "Wi-Fi is off" is '[.wifi.enabled, .request]' '[false,null]'
expect "Wi-Fi on" "$(ipc network setWifiEnabled true)" "ok"
wait_for "Wi-Fi is on" is '[.wifi.enabled, .request]' '[true,null]'
fake nm "refuse true"
expect "request NetworkManager refuses" "$(ipc probe connectWifi HomeNet correct-password)" "ok"
wait_long() { for _ in $(seq 1 130); do "$@" >/dev/null 2>&1 && return 0; sleep 0.1; done; return 1; }
check "reported as failed" wait_long is .failure '{"action":"connect","network":"HomeNet","reason":"failed"}'
expect "unknown failures leave no request" "$(snap .request)" "null"

section "scanning and traffic"
check "scans while consumed" grep -q "^call RequestScan$" "$tmp/nm.out"
ipc probe consume false false >/dev/null
expect "not scanning" "$(snap '[.scanning, .trafficActive]')" "[false,false]"
fake nm "refuse false"
ipc probe consume true true >/dev/null
wait_for "traffic read" is '.traffic | length > 0' true
ipc probe consume false false >/dev/null
wait_for "both stop" is '[.scanning, .trafficActive, (.traffic | length)]' '[false,false,0]'

section "NetworkManager stops"
stop_fake nm
wait_for "devices disappear" is .devices "[]"
expect "no primary connection" "$(snap .primary)" "null"

section "isolation"
check "names are not logged" bash -c "! grep -qE 'Office LAN|HomeNet|CafeNet|Wired connection|eth0|wlan0|wlan1' '$log'"
check "passwords are not logged" bash -c "! grep -qE 'correct-password|wrong-password|short$' '$log'"
check "fake NetworkManager refuses to run without the private-bus marker" bash -c "! env -u MAO_SHELL_TEST_PRIVATE_BUS python3 '$repo_root/tests/integration/lib/fake_networkmanager.py' </dev/null"
expect "the user's NetworkManager state is unchanged" "$(user_nm)" "$user_nm_before"

stop_shell
finish
