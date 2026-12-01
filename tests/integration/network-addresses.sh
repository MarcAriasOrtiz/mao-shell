#!/usr/bin/env bash
# Integration test for the IP addresses in services/network/NetworkService.qml
# (P3-012). The whole test runs in its own user and network namespace
# (`unshare -rn`), with dummy interfaces: the user's interfaces are not
# visible to it and are never changed.
#
# - addresses are read at startup and follow `ip monitor address` changes;
# - loopback and link-local addresses are left out;
# - the primary connection gets its device's addresses (fake NetworkManager);
# - a stopped monitor is restarted and changes made meanwhile are not lost;
# - addresses are not logged.

set -euo pipefail

if [[ "${MAO_SHELL_TEST_NETNS:-}" != "1" ]]; then
    if ! unshare -rn true 2>/dev/null; then
        echo "network-addresses: unprivileged user namespaces are not available (unshare -rn)" >&2
        exit 1
    fi
    exec unshare -rn env MAO_SHELL_TEST_NETNS=1 bash "$0" "$@"
fi

TEST_NAME="network-addresses"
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
    for _ in $(seq 1 50); do kill -0 "$nm_pid" 2>/dev/null || break; sleep 0.1; done
    kill -TERM "$nm_pid" 2>/dev/null || true
    nm_pid=""
}

trap 'stop_nm; stop_shell; stop_private_bus; cleanup' EXIT

snap() { ipc network snapshot | jq -c "$1"; }
is() { [[ "$(snap "$1")" == "$2" ]]; }
# The shell's own `ip monitor` child, by parent pid.
monitor_pid() { ps -o pid=,args= --ppid "$qs_pid" | awk '$2 ~ /(^|\/)ip$/ && $3 == "monitor" { print $1 }'; }

section "isolation"
expect "only loopback in this namespace" "$(ip -j link show | jq -r '[.[].ifname] | join(",")')" "lo"

start_private_system_bus
start_nm
start_shell
wait_for "addresses read" is .addressStatus '"ready"'
expect "loopback left out" "$(snap .interfaces)" "[]"
wait_for "one ip monitor running" test "$(monitor_pid | wc -l)" = 1

section "addresses follow changes"
ip link add eth0 type dummy
ip link set eth0 up
wait_for "new interface listed without addresses" is '.interfaces' '[{"name":"eth0","state":"unknown","ipv4":[],"ipv6":[]}]'
ip addr add 10.9.0.2/24 dev eth0
wait_for "IPv4 address appears" is '.interfaces[0].ipv4' '["10.9.0.2/24"]'
ip -6 addr add 2001:db8::2/64 dev eth0 nodad
wait_for "global IPv6 appears, link-local left out" is '.interfaces[0].ipv6' '["2001:db8::2/64"]'
ip link add vpn0 type dummy
ip addr add 100.64.0.1/32 dev vpn0
wait_for "second interface (VPN-like) listed" is '[.interfaces[].name]' '["eth0","vpn0"]'

section "primary connection"
nm "connectivity 4"
nm "wired eth0 Office LAN"
wait_for "primary carries the device's addresses" is '.primary | [.device, .ipv4, .ipv6]' '["eth0","10.9.0.2","2001:db8::2"]'
ip addr del 10.9.0.2/24 dev eth0
wait_for "primary IPv4 follows removal" is '.primary.ipv4' 'null'

section "monitor restart"
old="$(monitor_pid)"
kill -TERM "$old"
ip addr add 10.9.0.7/24 dev eth0
restarted() { local pid; pid="$(monitor_pid)"; [[ -n "$pid" && "$pid" != "$old" ]]; }
wait_for "monitor restarted" restarted
wait_for "change made while it was down is picked up" is '.interfaces[0].ipv4' '["10.9.0.7/24"]'
check "restart logged" grep -q "mao.core.command: ip monitor: exited" "$log"
ip link del vpn0
wait_for "removed interface disappears" is '[.interfaces[].name]' '["eth0"]'

section "logs"
check "addresses are not logged" bash -c "! grep -qE '10\\.9\\.0|2001:db8|100\\.64' '$log'"

last="$(monitor_pid)"
stop_shell
check "monitor stopped with the shell" bash -c "! kill -0 $last"
finish
