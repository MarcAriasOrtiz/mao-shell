#!/usr/bin/env bash
# Integration test for services/system/PowerService.qml and
# BrightnessService.qml (P4-017), on a private system bus with a fake UPower
# and logind (lib/fake_upower.py, lib/fake_logind.py), a fake sysfs tree and a
# fake notify-send: no real battery, backlight or notification is touched.

set -euo pipefail

TEST_NAME="power-service"
# shellcheck source=tests/integration/lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
# shellcheck source=tests/integration/lib/dbus.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/dbus.sh"
# shellcheck source=tests/integration/lib/fakes.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/fakes.sh"

trap 'stop_fakes; stop_shell; stop_private_bus; cleanup' EXIT

power() { ipc power snapshot | jq -c "$1"; }
power_is() { [[ "$(power "$1")" == "$2" ]]; }
light() { ipc brightness snapshot | jq -c "$1"; }
light_is() { [[ "$(light "$1")" == "$2" ]]; }
alerts() { grep -c . "$tmp/notify.log" 2>/dev/null || true; }
alerts_are() { [[ "$(alerts)" == "$1" ]]; }
backlight="$tmp/sysfs/class/backlight"

# notify-send that only records its arguments.
mkdir -p "$tmp/bin"
cat >"$tmp/bin/notify-send" <<SH
#!/bin/sh
printf '%s\n' "\$*" >>"$tmp/notify.log"
SH
chmod +x "$tmp/bin/notify-send"
run() { start_shell PATH="$tmp/bin:$PATH" MAO_SHELL_SYSFS_ROOT="$tmp/sysfs" MAO_SHELL_DEV_MODULE=tests/modules/PowerProbe.qml; }

section "nothing there"
run
wait_for "no UPower: unavailable" power_is .status '"unavailable"'
expect "no battery" "$(power .battery)" "null"
wait_for "no backlight: unavailable" light_is .status '"unavailable"'
expect "set refused" "$(ipc brightness set intel_backlight 50)" "unknown device"
stop_shell

section "desktop with UPower"
start_private_system_bus
start_fake upower fake_upower.py org.freedesktop.UPower
mkdir -p "$backlight/panel" "$backlight/broken"
echo 1000 >"$backlight/panel/max_brightness"
echo 600 >"$backlight/panel/brightness"
echo 5 >"$backlight/broken/brightness"
FAKE_SYSFS_ROOT="$tmp/sysfs" start_fake logind fake_logind.py org.freedesktop.login1
run
wait_for "ready" power_is .status '"ready"'
expect "no battery on a desktop" "$(power .battery)" "null"

section "battery"
fake upower "ac false"
fake upower "battery 42 2 5400"
wait_for "percent and state" power_is '[.battery.percent, .battery.state, .battery.charging]' '[42,"discharging",false]'
expect "time to empty" "$(power '[.battery.timeToEmpty, .battery.timeToFull, .runningOnBattery]')" '[5400,0,true]'
fake upower "ac true"
fake upower "battery 60 1 1800"
wait_for "charging" power_is '[.battery.charging, .battery.timeToFull, .runningOnBattery]' '[true,1800,false]'

section "alerts"
fake upower "ac false"
fake upower "battery 12 2 900"
wait_for "low" power_is .alertLevel '"low"'
wait_for "one alert" alerts_are 1
check "normal urgency" grep -q -- "--urgency=normal" "$tmp/notify.log"
fake upower "battery 10 2 800"
sleep 0.5
expect "no repeat while low" "$(alerts)" "1"
fake upower "battery 4 2 200"
wait_for "critical alert" alerts_are 2
check "critical urgency" grep -q -- "--urgency=critical" "$tmp/notify.log"
fake upower "ac true"
fake upower "battery 5 1 3000"
wait_for "charging re-arms" power_is .alertLevel '"none"'
fake upower "ac false"
fake upower "battery 13 2 900"
wait_for "low again" alerts_are 3
fake upower "ac true"
fake upower "battery 50 1 3000"
wait_for "none" power_is .alertLevel '"none"'
expect "alerts turned off" "$(ipc config set power.alerts false)" "ok"
fake upower "ac false"
fake upower "battery 3 2 100"
wait_for "critical" power_is .alertLevel '"critical"'
sleep 0.5
expect "alerts off: none sent" "$(alerts)" "3"
fake upower "no-battery"
wait_for "battery gone" power_is .battery 'null'

section "brightness"
wait_for "only the complete backlight" light_is '[.status, [.devices[] | [.name, .value, .max]]]' '["ready",[["panel",600,1000]]]'
expect "set" "$(ipc brightness set panel 25)" "ok"
wait_for "written through logind" grep -q "call SetBrightness backlight panel 250" "$tmp/logind.out"
expect "file" "$(cat "$backlight/panel/brightness")" "250"
ipc brightness set panel 0 >/dev/null
wait_for "never fully dark" grep -q "call SetBrightness backlight panel 1" "$tmp/logind.out"
expect "unknown device" "$(ipc brightness set ../panel 50)" "unknown device"
expect "not watched yet" "$(light .active)" "false"
echo 700 >"$backlight/panel/brightness"
ipc brightness acquire test >/dev/null
wait_for "outside change followed while watched" light_is '.devices[0].value' '700'
fake logind "fail denied"
ipc brightness set panel 50 >/dev/null
wait_for "failure reported" light_is '.errorString | startswith("SetBrightness")' 'true'
wait_for "value read back" light_is '.devices[0].value' '700'
fake logind "fail none"
ipc brightness set panel 50 >/dev/null
wait_for "works again" light_is '[.errorString, .devices[0].value]' '["",500]'
ipc brightness release test >/dev/null
expect "released" "$(light .active)" "false"

finish
