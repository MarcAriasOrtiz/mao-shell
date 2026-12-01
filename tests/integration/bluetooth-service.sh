#!/usr/bin/env bash
# Integration test for services/bluetooth/BluetoothService.qml (P3-008), on a
# private system bus (lib/dbus.sh) with a fake BlueZ (lib/fake_bluez.py): the
# user's adapter and devices are never seen, powered or connected.
#
# - without BlueZ the status is "unavailable";
# - adapter power and discovery state, and paired and connected devices with
#   battery, follow changes live;
# - power, connect and disconnect requests reach BlueZ, and refused requests
#   do not;
# - device names and addresses are not logged.

set -euo pipefail

TEST_NAME="bluetooth-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
# shellcheck source=tests/integration/lib/dbus.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/dbus.sh"
# shellcheck source=tests/integration/lib/fakes.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/fakes.sh"

trap 'stop_fakes; stop_shell; stop_private_bus; cleanup' EXIT

snap() { ipc bluetooth snapshot | jq -c "$1"; }
is() { [[ "$(snap "$1")" == "$2" ]]; }
dev() { printf '.devices[] | select(.address == "%s") | %s' "$1" "$2"; }
names() { snap '[.devices[].name]'; }

PAD=02:00:00:00:00:01    # paired headset
MOUSE=02:00:00:00:00:02  # paired mouse
NEW=02:00:00:00:00:03    # discovered, not paired

if ! python3 -c 'import gi; gi.require_version("Gio", "2.0")' 2>/dev/null; then
    echo "$TEST_NAME: python-gobject is not installed" >&2
    exit 1
fi

# The user's Bluetooth state, read-only, to check it is untouched.
user_bt() { env -u DBUS_SYSTEM_BUS_ADDRESS timeout 5 bluetoothctl show 2>/dev/null | grep -E 'Powered|PowerState|Discovering' || true; }
user_bt_before="$(user_bt)"

start_private_system_bus

section "without BlueZ"
start_shell
wait_for "initializing at first" is .status '"initializing"'
sleep 3.2
wait_for "unavailable after the grace period" is .status '"unavailable"'
expect "no adapter" "$(snap .adapter)" "null"
expect "no devices" "$(snap .devices)" "[]"
expect "power request refused" "$(ipc bluetooth setEnabled true)" "error: request refused"
check "warning logged" grep -q "mao.services.bluetooth: no Bluetooth adapter" "$log"
stop_shell

section "adapter"
start_fake bluez fake_bluez.py org.bluez
fake bluez "adapter hci0"
start_shell
wait_for "ready" is .status '"ready"'
expect "adapter state" "$(snap .adapter)" '{"id":"hci0","name":"test-host","enabled":true,"state":"enabled","discovering":false,"discoverable":false,"pairable":false}'
fake bluez "power hci0 off"
wait_for "power off from outside followed" is '.adapter | [.enabled, .state]' '[false,"disabled"]'

section "devices"
fake bluez "device hci0 $PAD audio-headset true Test Headset"
fake bluez "device hci0 $MOUSE input-mouse true Test Mouse"
fake bluez "device hci0 $NEW phone false Stranger Phone"
wait_for "paired devices listed, unpaired left out" is '[.devices[].name]' '["Test Headset","Test Mouse"]'
expect "headset fields" "$(snap "$(dev $PAD '[.type, .icon, .state, .connected, .paired, .battery]')")" '["headset","audio-headset","disconnected",false,true,null]'
expect "mouse type" "$(snap "$(dev $MOUSE .type)")" '"mouse"'
fake bluez "connected $MOUSE true"
wait_for "connected device first" is '[.devices[].name]' '["Test Mouse","Test Headset"]'
fake bluez "battery $MOUSE 80"
wait_for "battery appears" is "$(dev $MOUSE .battery)" 80
fake bluez "battery $MOUSE 35"
wait_for "battery follows" is "$(dev $MOUSE .battery)" 35
fake bluez "battery $MOUSE none"
wait_for "battery removed" is "$(dev $MOUSE .battery)" null

section "requests"
expect "connect refused while off" "$(ipc bluetooth connect $PAD)" "error: request refused"
expect "power on" "$(ipc bluetooth setEnabled true)" "ok"
wait_for "BlueZ got Powered=true" grep -q '^set Powered true$' "$tmp/bluez.out"
wait_for "adapter on" is .adapter.enabled true
expect "connect headset" "$(ipc bluetooth connect $PAD)" "ok"
wait_for "BlueZ got Connect" test "$(calls bluez "Connect $PAD")" = 1
wait_for "headset connected" is "$(dev $PAD .connected)" true
expect "connect refused when already connected" "$(ipc bluetooth connect $PAD)" "error: request refused"
expect "disconnect headset (lower case address)" "$(ipc bluetooth disconnect "${PAD,,}")" "ok"
wait_for "headset disconnected" is "$(dev $PAD .state)" '"disconnected"'
expect "disconnect refused when not connected" "$(ipc bluetooth disconnect $PAD)" "error: request refused"
expect "unpaired device refused (pairing is Phase 4)" "$(ipc bluetooth connect $NEW)" "error: request refused"
expect "unknown device refused" "$(ipc bluetooth connect 02:00:00:00:00:99)" "error: request refused"
expect "malformed address refused" "$(ipc bluetooth connect 'hci0; rm')" "error: request refused"
expect "bad power value" "$(ipc bluetooth setEnabled maybe)" 'error: expected true or false, got "maybe"'
sleep 0.5
expect "refused requests never reached BlueZ" "$(calls bluez "Connect .*")/$(calls bluez "Disconnect .*")" "1/1"
expect "power off" "$(ipc bluetooth setEnabled false)" "ok"
wait_for "adapter off, mouse disconnected with it" is '[.adapter.enabled, ([.devices[] | select(.connected)] | length)]' '[false,0]'
fake bluez "power hci0 blocked"
wait_for "rfkill block followed" is .adapter.state '"blocked"'
expect "power on refused while blocked" "$(ipc bluetooth setEnabled true)" "error: request refused"
expect "blocked write never sent" "$(grep -c '^set Powered' "$tmp/bluez.out")" "2"

section "removal"
fake bluez "remove $MOUSE"
wait_for "removed device disappears" is '[.devices[].name]' '["Test Headset"]'
stop_fake bluez stop
wait_for "BlueZ stopping removes the adapter" is .adapter null
wait_for "status unavailable" is .status '"unavailable"'
expect "no devices" "$(snap .devices)" "[]"

section "isolation"
check "names and addresses are not logged" bash -c "! grep -qE 'Test Headset|Test Mouse|Stranger|02:00:00' '$log'"
check "fake BlueZ refuses to run without the private-bus marker" bash -c "! env -u MAO_SHELL_TEST_PRIVATE_BUS python3 '$repo_root/tests/integration/lib/fake_bluez.py' </dev/null"
expect "the user's adapter state is unchanged" "$(user_bt)" "$user_bt_before"

stop_shell
finish
