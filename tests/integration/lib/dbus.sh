#!/usr/bin/env bash
# A private session D-Bus for integration tests. Source it after common.sh;
# do not run it.
#
# start_private_bus starts dbus-daemon with a minimal config (socket in the
# test directory, no service directories, so nothing is bus-activatable) and
# exports DBUS_SESSION_BUS_ADDRESS, so the shell and helpers started after it
# use that bus and never the user's. MAO_SHELL_TEST_PRIVATE_BUS=1 lets test
# helpers (lib/mpris_player.py) check that they run on it.
# tmp and cleanup come from common.sh.
# shellcheck disable=SC2154

bus_pid=""

start_private_bus() {
    local config="$tmp/session-bus.conf" address
    cat >"$config" <<CONF
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>session</type>
  <listen>unix:dir=$tmp</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
CONF
    exec {bus_fd}< <(dbus-daemon --config-file="$config" --nofork --print-address=1 --print-pid=1)
    read -r -u "$bus_fd" address
    read -r -u "$bus_fd" bus_pid
    if [[ -z "$address" || "$address" == "${user_bus_address:-}" ]]; then
        echo "private bus did not start" >&2
        exit 1
    fi
    export DBUS_SESSION_BUS_ADDRESS="$address" MAO_SHELL_TEST_PRIVATE_BUS=1
}

stop_private_bus() {
    if [[ -n "$bus_pid" ]] && kill -0 "$bus_pid" 2>/dev/null; then
        kill -TERM "$bus_pid" 2>/dev/null || true
    fi
    bus_pid=""
}

user_bus_address="${DBUS_SESSION_BUS_ADDRESS:-unix:path=${XDG_RUNTIME_DIR:-/run/user/$UID}/bus}"
