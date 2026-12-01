#!/usr/bin/env bash
# tmp, repo_root, cleanup and wait_for come from common.sh.
# shellcheck disable=SC2154
# A private PipeWire + WirePlumber for integration tests. Source it after
# common.sh; do not run it.
#
# The daemon (lib/pipewire-test.conf) has no hardware and listens only in
# $tmp/pw, and WirePlumber keeps its state there too, so the user's audio
# session, devices, defaults and volumes are never touched. Both get an
# unreachable session bus address, so they never talk to the user's bus.
# start_shell must get "${pw_shell_env[@]}" to connect the shell to it.

pw_dir="$tmp/pw"
pw_pid=""
wp_pid=""
# Environment for the shell (start_shell): only the PipeWire socket.
# shellcheck disable=SC2034
pw_shell_env=(PIPEWIRE_RUNTIME_DIR="$pw_dir")
# Environment for the daemon, WirePlumber, wpctl and pw-dump. PIPEWIRE_REMOTE
# is removed (env -u) so each tool picks its usual socket in the private
# runtime directory: WirePlumber needs the unrestricted "-manager" one.
pw_env=(PIPEWIRE_RUNTIME_DIR="$pw_dir" XDG_STATE_HOME="$pw_dir/state" XDG_CONFIG_HOME="$pw_dir/config" DBUS_SESSION_BUS_ADDRESS="unix:path=$pw_dir/no-bus")

# start_pipewire: starts the daemon and WirePlumber, and waits until both
# default devices are chosen.
start_pipewire() {
    mkdir -p "$pw_dir/state" "$pw_dir/config"
    env -u PIPEWIRE_REMOTE "${pw_env[@]}" pipewire -c "$repo_root/tests/integration/lib/pipewire-test.conf" >"$pw_dir/pipewire.log" 2>&1 &
    pw_pid=$!
    wait_for "private pipewire socket" test -S "$pw_dir/pipewire-0"
    env -u PIPEWIRE_REMOTE "${pw_env[@]}" wireplumber --profile policy >"$pw_dir/wireplumber.log" 2>&1 &
    wp_pid=$!
    wait_for "private default sink chosen" pw_default_is default.audio.sink mao_test_sink_a
    wait_for "private default source chosen" pw_default_is default.audio.source mao_test_source_a
}

# stop_pipewire: stops WirePlumber and the daemon started above (by PID).
stop_pipewire() {
    local pid
    for pid in "$wp_pid" "$pw_pid"; do
        if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
            kill -TERM "$pid" 2>/dev/null || true
            wait "$pid" 2>/dev/null || true
        fi
    done
    wp_pid=""
    pw_pid=""
}

# pw COMMAND...: runs a PipeWire tool against the private daemon, for at
# most 5 s.
pw() { env -u PIPEWIRE_REMOTE "${pw_env[@]}" timeout 5 "$@" 2>/dev/null; }

# pw_id NODE_NAME: the object id of a node.
pw_id() { pw pw-dump | jq -r --arg n "$1" '.[] | select(.type == "PipeWire:Interface:Node" and .info.props["node.name"] == $n) | .id'; }

# pw_default_is KEY NODE_NAME: the "default" metadata KEY names NODE_NAME.
pw_default_is() {
    pw pw-dump | jq -e --arg k "$1" --arg n "$2" \
        '.[] | select(.type == "PipeWire:Interface:Metadata" and .props["metadata.name"] == "default") | .metadata[] | select(.key == $k) | .value.name == $n' >/dev/null
}

# wp_volume NODE_NAME: "<volume> [MUTED]" as wpctl reports it, e.g. "0.40".
wp_volume() { pw wpctl get-volume "$(pw_id "$1")" | sed -E 's/^Volume: //'; }

trap 'stop_pipewire; cleanup' EXIT
