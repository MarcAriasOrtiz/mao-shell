#!/usr/bin/env bash
# Private D-Bus daemons for integration tests. Source it after common.sh; do
# not run it.
#
# start_private_bus starts dbus-daemon with a minimal config (socket in the
# test directory, no service directories, so nothing is bus-activatable) and
# exports DBUS_SESSION_BUS_ADDRESS, so the shell and helpers started after it
# use that bus and never the user's. start_private_system_bus does the same
# for the system bus (DBUS_SYSTEM_BUS_ADDRESS, and test_system_bus for
# start_shell). MAO_SHELL_TEST_PRIVATE_BUS=1 lets test helpers
# (lib/mpris_player.py, lib/fake_networkmanager.py) check that they run on one.
# tmp and cleanup come from common.sh.
# shellcheck disable=SC2154

bus_pids=()

# launch_bus NAME: starts a private dbus-daemon and prints its address.
launch_bus() {
    local config="$tmp/$1-bus.conf" dir="$tmp/$1-bus" address pid fd
    mkdir -p "$dir"
    cat >"$config" <<CONF
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>session</type>
  <listen>unix:dir=$dir</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
CONF
    exec {fd}< <(dbus-daemon --config-file="$config" --nofork --print-address=1 --print-pid=1)
    read -r -u "$fd" address
    read -r -u "$fd" pid
    if [[ -z "$address" || -z "$pid" ]]; then
        echo "private $1 bus did not start" >&2
        exit 1
    fi
    bus_pids+=("$pid")
    launched_address="$address"
}

start_private_bus() {
    launch_bus session
    if [[ "$launched_address" == "$user_bus_address" ]]; then exit 1; fi
    export DBUS_SESSION_BUS_ADDRESS="$launched_address" MAO_SHELL_TEST_PRIVATE_BUS=1
}

start_private_system_bus() {
    launch_bus system
    # Read by start_shell (common.sh).
    # shellcheck disable=SC2034
    test_system_bus="$launched_address"
    export DBUS_SYSTEM_BUS_ADDRESS="$launched_address" MAO_SHELL_TEST_PRIVATE_BUS=1
}

stop_private_bus() {
    local pid
    for pid in "${bus_pids[@]}"; do
        kill -0 "$pid" 2>/dev/null && kill -TERM "$pid" 2>/dev/null
    done
    bus_pids=()
}

user_bus_address="${DBUS_SESSION_BUS_ADDRESS:-unix:path=${XDG_RUNTIME_DIR:-/run/user/$UID}/bus}"
