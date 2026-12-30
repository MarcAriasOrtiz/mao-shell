#!/usr/bin/env bash
# Run mao-shell inside a nested Hyprland, isolated from the user's session.
#
# The nested compositor opens as a window in the current Wayland session and
# gets its own Wayland socket and Hyprland instance. Quickshell is started on
# that socket only, so the user's desktop and any running shell are untouched.
#
# Power actions (suspend, reboot...) are never executed: logind is the real one,
# so the shell runs with MAO_SHELL_SESSION_DRY_RUN=1.
#
# By default the shell shares the user's session D-Bus. With --private-bus it
# gets its own bus, so services that claim a bus name (notification server,
# tray watcher) can be tested without touching the user's desktop.

set -euo pipefail

usage() {
    cat <<'EOF'
Usage: scripts/run-nested.sh [options]

Starts a nested Hyprland and runs mao-shell from this repository inside it.

Options:
  --check SECONDS   Non-interactive check: start, wait SECONDS, verify the shell
                    is alive and loaded without QML errors, stop it cleanly and
                    exit 0 on success. Without this option the session stays open
                    until the nested Hyprland window is closed or Ctrl+C.
  --keep-logs       Keep the log directory after a successful --check.
  --dev-module PATH Also load PATH (a .qml file relative to the repository, for
                    example tests/visual/ComponentPreview.qml) as a development
                    module, through MAO_SHELL_DEV_MODULE.
  --dev-module-kind KIND
                    global (default) or screen: a screen development module
                    gets one instance per monitor (MAO_SHELL_DEV_MODULE_KIND).
                    With --hotplug, its instances must follow the monitors.
  --temp-config     Give the shell temporary XDG_CONFIG_HOME and XDG_STATE_HOME inside the log
                    directory, so settings changed during the run (for example
                    through qs ipc call config set) never touch the user's
                    ~/.config/mao-shell.
  --private-bus     Run the shell on its own session D-Bus (dbus-run-session with
                    a minimal config in the log directory, no activatable
                    services). Names the shell claims stay off the user's bus.
                    It also hides the real session: MPRIS players, the tray and
                    the user's notification daemon are not visible to the shell.
                    With --check, the shell must have no connection on the
                    user's bus and every name it owns must be on the private bus.
  --fake-media      Private PipeWire with test devices and two fake MPRIS players,
                    so audio and media controls never reach the real ones. Implies
                    --private-bus.
  --fake-network    Private system bus with a fake NetworkManager (Ethernet, Wi-Fi and
                    networks), so network controls never reach the real one. Other
                    system services (Bluetooth, power) are not visible either.
  --fake-bluetooth  The same with a fake BlueZ (devices to pair with every kind of
                    question), so Bluetooth controls never reach the real one. Can be
                    combined with --fake-network; without it, there is no network.
  --fake-power      The same with a fake UPower (a laptop battery at 42 %, discharging,
                    AC unplugged) and logind, and a fake backlight read from a
                    temporary sysfs tree, so brightness never reaches a real one.
                    Can be combined with --fake-network and --fake-bluetooth.
  --fake-tray       Two fake tray items (one with a menu and submenu, one drawn
                    from pixels) on the private bus. Implies --private-bus.
  --fake-weather    A local fake weather and geolocation server and a temporary
                    cache. Without it (or --real-weather) weather requests go to
                    a closed local port, so nothing leaves the machine.
  --real-weather    Let the shell ask ipwho.is and Open-Meteo for real, with a
                    temporary cache. Only with the user's agreement.
  --fake-updates    Fake checkupdates and yay (a few pending packages) and a temporary
                    cache, so no real check or update runs. Change their result with
                    the files in <log directory>/updates (see fake-update-tool).
  --hotplug         With --check: add a virtual output to the nested Hyprland,
                    change its scale, remove it, and check that the shell's
                    per-monitor scopes follow (qs ipc call screens ...).
  --screenshot FILE With --check: capture the nested output with grim into FILE
                    (PNG) before stopping. Only the nested compositor is captured.
  --dry-run         Print what would be done without starting anything.

The clipboard history of a nested session is a temporary cliphist database
in the log directory: the user's own history is never read or changed.
Wallpapers applied in a nested session are shown only in its window (its own
awww-daemon, with a temporary cache). The colour script is a stand-in: it
runs Wallust with the user's settings but only the mao-shell template, into a
palette of the nested shell's own (a copy of the user's at start), so the
user's wallpaper, palette, templates, terminals and Waybar never change.
The selector's thumbnails and palettes are temporary too (in the log
directory).
The files view (dashboard) shows a sample trash and sample recent files in
the log directory, never the user's own.
  -h, --help        Show this help.

Logs are written to a temporary directory under $XDG_RUNTIME_DIR, printed at
the end of the run.
EOF
}

check_seconds=""
keep_logs=0
dry_run=0
dev_module=""
dev_module_kind="global"
screenshot=""
hotplug=0
temp_config=0
private_bus=0
fake_media=0
fake_network=0
fake_power=0
fake_bluetooth=0
fake_updates=0
fake_tray=0
fake_weather=0
real_weather=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --check)
            [[ $# -ge 2 && "$2" =~ ^[0-9]+$ && "$2" -gt 0 ]] || { echo "error: --check needs a positive number of seconds" >&2; exit 2; }
            check_seconds="$2"
            shift 2
            ;;
        --keep-logs) keep_logs=1; shift ;;
        --hotplug) hotplug=1; shift ;;
        --temp-config) temp_config=1; shift ;;
        --private-bus) private_bus=1; shift ;;
        --fake-network) fake_network=1; shift ;;
        --fake-power) fake_power=1; shift ;;
        --fake-updates) fake_updates=1; shift ;;
        --fake-bluetooth) fake_bluetooth=1; shift ;;
        --fake-media) fake_media=1; private_bus=1; shift ;;
        --fake-tray) fake_tray=1; private_bus=1; shift ;;
        --fake-weather) fake_weather=1; shift ;;
        --real-weather) real_weather=1; shift ;;
        --dev-module)
            [[ $# -ge 2 && -n "$2" ]] || { echo "error: --dev-module needs a path" >&2; exit 2; }
            dev_module="$2"
            shift 2
            ;;
        --dev-module-kind)
            [[ $# -ge 2 && ( "$2" == global || "$2" == screen ) ]] || { echo "error: --dev-module-kind needs global or screen" >&2; exit 2; }
            dev_module_kind="$2"
            shift 2
            ;;
        --screenshot)
            [[ $# -ge 2 && -n "$2" ]] || { echo "error: --screenshot needs a file" >&2; exit 2; }
            screenshot="$2"
            shift 2
            ;;
        --dry-run) dry_run=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "error: unknown option: $1" >&2; usage >&2; exit 2 ;;
    esac
done

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
startup_timeout=20
stop_timeout=10
hotplug_output="MAO-TEST-1"
hotplug_timeout=10
hotplug_cycles=3

log() { printf '[run-nested] %s\n' "$*"; }
fail() { printf '[run-nested] FAIL: %s\n' "$*" >&2; exit 1; }

# --- Preconditions -----------------------------------------------------------

missing=()
for tool in Hyprland hyprctl qs jq; do
    command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
done
[[ ${#missing[@]} -eq 0 ]] || fail "missing tools: ${missing[*]} (install them manually; this script never installs packages)"
[[ -n "${WAYLAND_DISPLAY:-}" ]] || fail "WAYLAND_DISPLAY is not set; run this from a Wayland session"
[[ -n "${XDG_RUNTIME_DIR:-}" && -d "${XDG_RUNTIME_DIR}" ]] || fail "XDG_RUNTIME_DIR is not set or missing"
[[ -f "$repo_root/shell.qml" ]] || fail "no shell.qml in $repo_root"
if [[ -n "$dev_module" ]]; then
    [[ "$dev_module" == *.qml && "$dev_module" != /* && "/$dev_module/" != */../* ]] \
        || fail "--dev-module must be a relative .qml path inside the repository: $dev_module"
    [[ -f "$repo_root/$dev_module" ]] || fail "--dev-module file not found: $repo_root/$dev_module"
fi
[[ $hotplug -eq 0 || -n "$check_seconds" ]] || fail "--hotplug needs --check"
if [[ $private_bus -eq 1 ]]; then
    for tool in dbus-run-session busctl; do
        command -v "$tool" >/dev/null 2>&1 || fail "--private-bus needs $tool (install it manually; this script never installs packages)"
    done
fi
if [[ $fake_media -eq 1 ]]; then
    for tool in pipewire wireplumber wpctl pw-dump python3; do
        command -v "$tool" >/dev/null 2>&1 || fail "--fake-media needs $tool (install it manually; this script never installs packages)"
    done
fi
[[ $fake_weather -eq 1 && $real_weather -eq 1 ]] && fail "--fake-weather and --real-weather cannot be combined"
if [[ $fake_weather -eq 1 || $real_weather -eq 1 ]]; then
    command -v curl >/dev/null 2>&1 || fail "the weather needs curl (install it manually; this script never installs packages)"
fi
if [[ $fake_tray -eq 1 || $fake_weather -eq 1 ]]; then
    command -v python3 >/dev/null 2>&1 || fail "--fake-tray needs python3 (install it manually; this script never installs packages)"
fi
if [[ $fake_network -eq 1 || $fake_bluetooth -eq 1 || $fake_power -eq 1 ]]; then
    for tool in dbus-daemon python3; do
        command -v "$tool" >/dev/null 2>&1 || fail "--fake-network, --fake-bluetooth and --fake-power need $tool (install it manually; this script never installs packages)"
    done
fi
user_bus="${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"
if [[ -n "$screenshot" ]]; then
    [[ -n "$check_seconds" ]] || fail "--screenshot needs --check"
    command -v grim >/dev/null 2>&1 || fail "--screenshot needs grim (install it manually; this script never installs packages)"
    [[ -d "$(dirname "$screenshot")" ]] || fail "--screenshot directory does not exist: $(dirname "$screenshot")"
fi

if [[ $dry_run -eq 1 ]]; then
    log "dry run, nothing will be started"
    log "would create a log directory: $XDG_RUNTIME_DIR/mao-shell-dev.XXXXXX"
    log "would write a minimal Hyprland Lua config there and verify it (Hyprland --verify-config)"
    log "would start: Hyprland -c <dir>/hyprland.lua  (nested, on $WAYLAND_DISPLAY)"
    log "would start: qs -n -p $repo_root  (on the nested socket only)"
    [[ -n "$dev_module" ]] && log "would load the development module $dev_module as a $dev_module_kind module (MAO_SHELL_DEV_MODULE)"
    [[ $temp_config -eq 1 ]] && log "would use a temporary XDG_CONFIG_HOME in the log directory"
    [[ $private_bus -eq 1 ]] && log "would start qs under dbus-run-session with a private bus config in the log directory"
    [[ $fake_media -eq 1 ]] && log "would start a private PipeWire and two fake MPRIS players on the private bus"
    [[ $fake_tray -eq 1 ]] && log "would start two fake tray items on the private bus"
    [[ $fake_weather -eq 1 ]] && log "would start a local fake weather server and use a temporary weather cache"
    [[ $real_weather -eq 1 ]] && log "would let the shell ask ipwho.is and Open-Meteo, with a temporary weather cache"
    [[ $fake_weather -eq 0 && $real_weather -eq 0 ]] && log "would send weather requests to a closed local port"
    [[ $fake_network -eq 1 ]] && log "would start a private system bus with a fake NetworkManager"
    [[ $fake_bluetooth -eq 1 ]] && log "would start a private system bus with a fake BlueZ"
    [[ $fake_power -eq 1 ]] && log "would start a private system bus with a fake UPower and logind, and a fake backlight in the log directory"
    [[ $fake_updates -eq 1 ]] && log "would use fake update tools and a temporary cache"
    [[ $hotplug -eq 1 ]] && log "would add, rescale and remove the virtual output $hotplug_output on the nested Hyprland only (hyprctl -i <nested instance>)"
    [[ -n "$screenshot" ]] && log "would capture the nested output with grim into $screenshot"
    if [[ -n "$check_seconds" ]]; then
        log "would wait ${check_seconds}s, check the log, stop qs with 'qs kill --pid' and stop the nested Hyprland with SIGTERM"
    else
        log "would wait until the nested Hyprland exits or Ctrl+C, then stop both processes"
    fi
    exit 0
fi

# --- Setup -------------------------------------------------------------------

# A run that was killed (SIGKILL) could not delete its weather cache, which
# holds a location: remove those of runs whose nested Hyprland is gone.
for old_weather in "$XDG_RUNTIME_DIR"/mao-shell-dev.*/weather; do
    [[ -d "$old_weather" ]] || continue
    old_dir="${old_weather%/weather}"
    pgrep -f -- "$old_dir/hyprland.lua" >/dev/null 2>&1 || rm -rf -- "$old_weather"
done
work_dir="$(mktemp -d "$XDG_RUNTIME_DIR/mao-shell-dev.XXXXXX")"
hypr_config="$work_dir/hyprland.lua"
hypr_log="$work_dir/hyprland.log"
qs_log="$work_dir/quickshell.log"
hypr_pid=""
qs_pid=""
bus_pid=""
bus_config="$work_dir/session-bus.conf"
success=0
player_pids=()
weather_pid=""

cat >"$hypr_config" <<'EOF'
-- Minimal nested Hyprland config generated by mao-shell scripts/run-nested.sh.
hl.config({ autogenerated = false })

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = 1,
})

hl.config({
    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
    },
    ecosystem = {
        no_update_news  = true,
        no_donation_nag = true,
    },
})

-- Keep windows tiled, as the user's configuration does: some applications ask
-- to be maximized and would cover the others.
hl.window_rule({ name = "suppress-maximize", match = { class = ".*" }, suppress_event = "maximize" })

-- Blur behind mao-shell's frame, as a layer rule would do in the user's
-- session. Only pixels with alpha above 0 are blurred.
hl.layer_rule({ name = "mao-shell-frame-blur", match = { namespace = "mao-shell-frame" }, blur = true, ignore_alpha = 0 })
hl.layer_rule({ name = "mao-shell-overlay-blur", match = { namespace = "mao-shell-overlay" }, blur = true, ignore_alpha = 0.7 })
hl.layer_rule({ name = "mao-shell-scrim-blur", match = { namespace = "mao-shell-scrim" }, blur = true, ignore_alpha = 0 })
hl.layer_rule({ name = "mao-shell-panel-blur", match = { namespace = "mao-shell-panel" }, blur = true, ignore_alpha = 0 })

-- Test binds for mao-shell's global shortcuts (nested instance only). The
-- user's own binds are a separate proposal (docs/HYPRLAND_INTEGRATION.md);
-- SUPER + C is only used here, the user's config binds it to closing windows.
hl.bind("SUPER + C", hl.dsp.global("mao-shell:panel-clock"))
hl.bind("SUPER + SPACE", hl.dsp.global("mao-shell:launcher"))
-- Plain keys: the outer session takes its own SUPER binds first.
hl.bind("F1", hl.dsp.global("mao-shell:launcher"))
hl.bind("F2", hl.dsp.global("mao-shell:power-menu"))
hl.bind("F3", hl.dsp.global("mao-shell:dashboard"))
hl.bind("F4", hl.dsp.global("mao-shell:wallpapers"))
hl.bind("SUPER + ESCAPE", hl.dsp.global("mao-shell:panel-close"))
EOF

# The same keyboard layout as the user's session, read (never changed) with
# hyprctl getoption. Values outside a safe character set are left out, since
# they are written into Lua.
keyboard_config() {
    local option value json lines=()
    [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 || return 0
    for option in kb_layout kb_variant kb_model kb_options kb_rules; do
        json="$(hyprctl getoption "input:$option" -j 2>/dev/null)" || continue
        value="$(jq -r '.str // empty' <<<"$json" 2>/dev/null)" || continue
        [[ "$value" =~ ^[A-Za-z0-9_,:+().-]*$ ]] || { log "warning: ignoring the session's $option: unexpected characters"; continue; }
        lines+=("        $option = \"$value\",")
    done
    [[ ${#lines[@]} -gt 0 ]] || return 0
    printf '%s\n' "" "-- Keyboard layout copied from the user's session." "hl.config({" "    input = {" "${lines[@]}" "    }," "})"
}
keyboard_config >>"$hypr_config"

# The same blur strength as the user's session (read, never changed), so the
# blur behind mao-shell's surfaces looks as it will there.
blur_config() {
    local option value json lines=()
    [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 || return 0
    for option in size passes; do
        json="$(hyprctl getoption "decoration:blur:$option" -j 2>/dev/null)" || continue
        value="$(jq -r '.int // empty' <<<"$json" 2>/dev/null)" || continue
        [[ "$value" =~ ^[0-9]{1,3}$ ]] || continue
        lines+=("            $option = $value,")
    done
    [[ ${#lines[@]} -gt 0 ]] || return 0
    printf '%s\n' "" "-- Blur strength copied from the user's session." "hl.config({" "    decoration = {" "        blur = {" "${lines[@]}" "        }," "    }," "})"
}
blur_config >>"$hypr_config"

# The same gaps and border as the user's session (read, never changed), so
# windows sit as close to the bars as they will there. Hyprland's default
# gaps (20) are much wider. Gaps that differ per side are left out.
gaps_config() {
    local option value json lines=()
    [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 || return 0
    for option in gaps_in gaps_out border_size; do
        json="$(hyprctl getoption "general:$option" -j 2>/dev/null)" || continue
        value="$(jq -r 'if .int != null then .int else (.css // "" | split(" ") | unique | if length == 1 then .[0] else "" end) end' <<<"$json" 2>/dev/null)" || continue
        [[ "$value" =~ ^[0-9]{1,3}$ ]] || { log "warning: not copying the session's $option (not one number)"; continue; }
        lines+=("        $option = $value,")
    done
    [[ ${#lines[@]} -gt 0 ]] || return 0
    printf '%s\n' "" "-- Gaps and border copied from the user's session." "hl.config({" "    general = {" "${lines[@]}" "    }," "})"
}
gaps_config >>"$hypr_config"

# Stop a process we started: SIGTERM, wait, report if it does not exit.
stop_pid() {
    local pid="$1" name="$2" waited=0
    kill -0 "$pid" 2>/dev/null || return 0
    kill -TERM "$pid" 2>/dev/null || true
    while kill -0 "$pid" 2>/dev/null && [[ $waited -lt $stop_timeout ]]; do
        sleep 1
        waited=$((waited + 1))
    done
    if kill -0 "$pid" 2>/dev/null; then
        log "warning: $name (pid $pid) did not exit after SIGTERM; leaving it for manual inspection"
        return 1
    fi
}

cleanup() {
    local status=$?
    trap - EXIT INT TERM
    [[ -n "$qs_pid" ]] && stop_pid "$qs_pid" "quickshell" || true
    for pid in "${player_pids[@]}"; do kill -TERM "$pid" 2>/dev/null || true; done
    [[ -n "$weather_pid" ]] && kill -TERM "$weather_pid" 2>/dev/null || true
    # The weather cache holds a location: never kept, whatever the outcome.
    [[ $fake_weather -eq 1 || $real_weather -eq 1 ]] && rm -rf "${work_dir:?}/weather" || true
    [[ $fake_media -eq 1 ]] && stop_pipewire || true
    [[ $fake_network -eq 1 || $fake_bluetooth -eq 1 || $fake_power -eq 1 ]] && { stop_fakes; stop_private_bus; } || true
    [[ -n "$bus_pid" ]] && stop_pid "$bus_pid" "dbus-run-session" || true
    [[ -n "$hypr_pid" ]] && stop_pid "$hypr_pid" "nested Hyprland" || true
    if [[ $success -eq 1 && -n "$check_seconds" && $keep_logs -eq 0 ]]; then
        rm -f "$hypr_config" "$hypr_log" "$qs_log" "$bus_config"
        [[ $temp_config -eq 1 ]] && rm -rf "${work_dir:?}/config"
        [[ $fake_media -eq 1 ]] && rm -rf "${work_dir:?}/pw" "${work_dir:?}"/player-* "${work_dir:?}/cover.png"
        [[ $fake_tray -eq 1 ]] && rm -f "${work_dir:?}"/tray-*
        rm -rf "${work_dir:?}/weather" "${work_dir:?}"/weather.*
        [[ $fake_updates -eq 1 ]] && rm -rf "${work_dir:?}/updates"
        [[ $fake_power -eq 1 ]] && rm -rf "${work_dir:?}/sysfs"
        rmdir "$work_dir" 2>/dev/null || true
    else
        log "logs: $work_dir"
    fi
    exit "$status"
}
if [[ $fake_media -eq 1 || $fake_tray -eq 1 || $fake_network -eq 1 || $fake_bluetooth -eq 1 || $fake_power -eq 1 ]]; then
    # What the files in tests/integration/lib expect from their caller.
    tmp="$work_dir"
    wait_for() {
        local name="$1"; shift
        for _ in $(seq 1 50); do "$@" >/dev/null 2>&1 && return 0; sleep 0.1; done
        fail "$name (timed out)"
    }
fi
if [[ $fake_media -eq 1 ]]; then
    # shellcheck source=tests/integration/lib/pipewire.sh
    source "$repo_root/tests/integration/lib/pipewire.sh"
fi
if [[ $fake_network -eq 1 || $fake_bluetooth -eq 1 || $fake_power -eq 1 ]]; then
    # shellcheck source=tests/integration/lib/dbus.sh
    source "$repo_root/tests/integration/lib/dbus.sh"
    # shellcheck source=tests/integration/lib/fakes.sh
    source "$repo_root/tests/integration/lib/fakes.sh"
fi
trap cleanup EXIT
trap 'exit 130' INT TERM

verify_output="$(Hyprland --verify-config -c "$hypr_config" 2>&1 || true)"
grep -q "config ok" <<<"$verify_output" || fail "nested Hyprland config rejected: $verify_output"

# --- Start nested Hyprland -----------------------------------------------------

log "starting nested Hyprland"
env -u HYPRLAND_INSTANCE_SIGNATURE Hyprland -c "$hypr_config" >"$hypr_log" 2>&1 &
hypr_pid=$!

instance_sig=""
nested_socket=""
for ((i = 0; i < startup_timeout; i++)); do
    kill -0 "$hypr_pid" 2>/dev/null || fail "nested Hyprland exited during startup (see $hypr_log)"
    instance_json="$(hyprctl instances -j 2>/dev/null || true)"
    instance_sig="$(jq -r --argjson pid "$hypr_pid" '.[] | select(.pid == $pid) | .instance' <<<"$instance_json" 2>/dev/null || true)"
    nested_socket="$(jq -r --argjson pid "$hypr_pid" '.[] | select(.pid == $pid) | .wl_socket' <<<"$instance_json" 2>/dev/null || true)"
    [[ -n "$instance_sig" && -n "$nested_socket" && -S "$XDG_RUNTIME_DIR/$nested_socket" ]] && break
    sleep 1
done
[[ -n "$instance_sig" && -n "$nested_socket" ]] || fail "nested Hyprland did not register an instance within ${startup_timeout}s"
[[ "$nested_socket" != "$WAYLAND_DISPLAY" ]] || fail "nested socket equals the user's socket ($nested_socket); refusing to continue"
log "nested Hyprland pid $hypr_pid on $nested_socket"

# The nested instance can register its window output late, or only its
# placeholder "FALLBACK" monitor (invisible). Start the shell only once a real
# output exists, otherwise windows end up on the invisible placeholder.
real_output=""
for ((i = 0; i < startup_timeout; i++)); do
    kill -0 "$hypr_pid" 2>/dev/null || fail "nested Hyprland exited during startup (see $hypr_log)"
    real_output="$(hyprctl -i "$instance_sig" monitors -j 2>/dev/null | jq -r '[.[] | select(.name != "FALLBACK")][0].name // empty' 2>/dev/null || true)"
    [[ -n "$real_output" ]] && break
    sleep 1
done
[[ -n "$real_output" ]] || fail "nested Hyprland has no real output after ${startup_timeout}s, only the FALLBACK placeholder (see $hypr_log)"
log "nested output: $real_output"

# --- Start Quickshell on the nested socket ------------------------------------

log "starting quickshell from $repo_root"
# Development mode: debug output for every mao-shell log category (mao.*).
[[ -n "$dev_module" ]] && log "development module: $dev_module ($dev_module_kind)"
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
# The user's Hyprland configuration, only read (window rules import, P5-016),
# also with --temp-config.
user_hypr_config="$config_home/hypr/hyprland.lua"
if [[ $temp_config -eq 1 ]]; then
    config_home="$work_dir/config"
    mkdir -p "$config_home"
    log "temporary config: $config_home"
fi
state_home="${XDG_STATE_HOME:-$HOME/.local/state}"
[[ $temp_config -eq 1 ]] && state_home="$work_dir/config/state"
# Stands in for the user's Wallust script: records the path it was given and,
# when Wallust is installed, runs it with a configuration of its own: the
# user's settings (backend, palette...), but only the mao-shell template, a
# private cache (emptied after each run: Wallust keeps 20 to 120 MB per image
# there, and this directory is in RAM) and no terminal sequences. Its palette is the nested shell's
# (MAO_SHELL_THEME_PALETTE), so the colours change inside the nested session
# only; the user's palette, templates and terminals are untouched.
# Files and trash (P4-025): a sample trash and list of recent files in the log
# directory, so the files view never restores or deletes the user's own.
sample="$work_dir/files-sample"
mkdir -p "$sample/Documentos" "$sample/Trash/files/Carpeta borrada" "$sample/Trash/info"
for name in "informe.txt" "notas de clase.md" "presupuesto.csv"; do
    printf 'mao-shell sample file\n' >"$sample/Documentos/$name"
done
{
    printf '<?xml version="1.0" encoding="UTF-8"?>\n<xbel version="1.0">\n'
    printf '  <bookmark href="file://%s/Documentos/informe.txt" modified="2026-12-06T10:00:00Z"/>\n' "$sample"
    printf '  <bookmark href="file://%s/Documentos/notas%%20de%%20clase.md" modified="2026-12-05T10:00:00Z"/>\n' "$sample"
    printf '  <bookmark href="file://%s/Documentos/presupuesto.csv" modified="2026-12-04T10:00:00Z"/>\n' "$sample"
    printf '</xbel>\n'
} >"$sample/recently-used.xbel"
trash_sample() {
    printf '[Trash Info]\nPath=%s\nDeletionDate=%s\n' "$2" "$3" >"$sample/Trash/info/$1.trashinfo"
}
for name in "foto vieja.jpg" "borrador.txt"; do
    printf 'mao-shell sample file\n' >"$sample/Trash/files/$name"
done
printf 'mao-shell sample file\n' >"$sample/Trash/files/Carpeta borrada/dentro.txt"
trash_sample "foto vieja.jpg" "$sample/Documentos/foto%20vieja.jpg" "2026-12-06T09:00:00"
trash_sample "borrador.txt" "$sample/Documentos/borrador.txt" "2026-12-05T18:30:00"
trash_sample "Carpeta borrada" "$sample/Carpeta%20borrada" "2026-12-01T12:00:00"

wallust_dir="$work_dir/wallust"
mkdir -p "$wallust_dir/templates" "$wallust_dir/cache"
user_wallust="${XDG_CONFIG_HOME:-$HOME/.config}/wallust/wallust.toml"
{
    [[ -r "$user_wallust" ]] && sed '/^[[:space:]]*\[/,$d' "$user_wallust"
    printf '\n[templates]\nmao-shell.template = "mao-shell.json"\nmao-shell.target = "%s"\n' "$work_dir/palette.json"
} >"$wallust_dir/wallust.toml"
cp "$repo_root/config/wallust/mao-shell.json" "$wallust_dir/templates/"
# Starts with the user's current colours.
cp "${XDG_CACHE_HOME:-$HOME/.cache}/mao-shell/wallust.json" "$work_dir/palette.json" 2>/dev/null || true
cat >"$work_dir/fake-wallpaper-colors" <<FAKE
#!/bin/sh
path=\$(cat "$work_dir/wallpaper-path")
printf '%s colours for: %s\\n' "\$(date +%T)" "\$path" >>"$work_dir/wallpaper-colors.log"
command -v wallust >/dev/null 2>&1 || exit 0
XDG_CACHE_HOME="$wallust_dir/cache" wallust -d "$wallust_dir" run -s -q "\$path" >>"$work_dir/wallpaper-colors.log" 2>&1
status=\$?
rm -rf "$wallust_dir/cache"
exit \$status
FAKE
chmod +x "$work_dir/fake-wallpaper-colors"
# A made-up disk for the cleanup (P7-001), of a few MB.
sample_disk() { mkdir -p "$work_dir/cleanup/home/$1" && head -c "$2" /dev/zero >"$work_dir/cleanup/home/$1/sample"; }
sample_disk .cache/spotify/Data/00 21000000
sample_disk .cache/wallust/a 4400000
sample_disk .cache/BraveSoftware/a 2300000
sample_disk .cache/mozilla/a 360000
sample_disk .cache/thumbnails/a 106000
sample_disk .cache/go-build/a 350000
sample_disk .cache/yay/some-git 5500000
sample_disk .local/share/Trash/files/old 240000
# Variables removed from the shell's environment. Kept apart, because every
# addition below prepends assignments after a bare "env".
qs_unset=()
# MAO_CONFIG_DIR: the user's Mao-Term never takes the test colours.
qs_command=(env MAO_CONFIG_DIR="$work_dir/mao-term" MAO_SHELL_LOGIN_DIR="$work_dir/login" MAO_SHELL_REFIND_DIR="$work_dir/refind" MAO_SHELL_CLEANUP_ROOT="$work_dir/cleanup" XDG_CONFIG_HOME="$config_home" XDG_STATE_HOME="$state_home" WAYLAND_DISPLAY="$nested_socket" HYPRLAND_INSTANCE_SIGNATURE="$instance_sig"
    MAO_SHELL_DEV_MODULE="$dev_module" MAO_SHELL_DEV_MODULE_KIND="$dev_module_kind"
    MAO_SHELL_SESSION_DRY_RUN=1 MAO_SHELL_HYPR_CONFIG="$hypr_config"
    MAO_SHELL_CLIPHIST_DB="$work_dir/cliphist.db" MAO_SHELL_CLIPBOARD_PREVIEW_DIR="$work_dir/clipboard"
    MAO_SHELL_WALLPAPER_SCRIPT="$work_dir/fake-wallpaper-colors" MAO_SHELL_WALLPAPER_PATH_FILE="$work_dir/wallpaper-path"
    MAO_SHELL_AWWW_CACHE="$work_dir/awww-cache" MAO_SHELL_THEME_PALETTE="$work_dir/palette.json"
    MAO_SHELL_WALLUST_CONFIG="$wallust_dir/wallust.toml" MAO_SHELL_WALLUST_DIR="$wallust_dir"
    MAO_SHELL_WALLPAPER_CACHE="$work_dir/wallpapers"
    MAO_SHELL_TRASH_DIR="$sample/Trash" MAO_SHELL_RECENT_FILE="$sample/recently-used.xbel"
    MAO_SHELL_PRIVATE_BUS="$private_bus" MAO_SHELL_USER_BUS="$user_bus"
    MAO_SHELL_HYPR_RULES_CONFIG="$user_hypr_config"
    qs -n --no-color --log-times --log-rules "mao.*.debug=true" -p "$repo_root")
if [[ $fake_media -eq 1 ]]; then
    start_pipewire
    qs_unset+=(-u PIPEWIRE_REMOTE)
    qs_command=(env "${pw_shell_env[@]}" "${qs_command[@]:1}")
    log "private PipeWire: $pw_dir (wpctl: PIPEWIRE_RUNTIME_DIR=$pw_dir wpctl status)"
fi
if [[ $fake_network -eq 1 || $fake_bluetooth -eq 1 || $fake_power -eq 1 ]]; then
    launch_bus system
    system_bus="$launched_address"
    qs_command=(env DBUS_SYSTEM_BUS_ADDRESS="$system_bus" "${qs_command[@]:1}")
fi
if [[ $fake_network -eq 1 ]]; then
    DBUS_SYSTEM_BUS_ADDRESS="$system_bus" MAO_SHELL_TEST_PRIVATE_BUS=1 \
        start_fake nm fake_networkmanager.py org.freedesktop.NetworkManager
    for command in "connectivity 4" "wired eth-test Red de prueba" "wifi wlan-test" "ap wlan-test Casa 82" \
        "ap wlan-test Vecino 45" "ap wlan-test Cafeteria 30 open"; do
        fake nm "$command"
    done
    log "fake NetworkManager: the Wi-Fi password is correct-password; commands: echo 'wired-state eth-test down' > $work_dir/nm.in"
fi
if [[ $fake_power -eq 1 ]]; then
    sysfs_dir="$work_dir/sysfs"
    mkdir -p "$sysfs_dir/class/backlight/fake_backlight"
    echo 1000 >"$sysfs_dir/class/backlight/fake_backlight/max_brightness"
    echo 600 >"$sysfs_dir/class/backlight/fake_backlight/brightness"
    DBUS_SYSTEM_BUS_ADDRESS="$system_bus" MAO_SHELL_TEST_PRIVATE_BUS=1 start_fake upower fake_upower.py org.freedesktop.UPower
    fake upower "ac false"
    fake upower "battery 42 2 5400"
    DBUS_SYSTEM_BUS_ADDRESS="$system_bus" MAO_SHELL_TEST_PRIVATE_BUS=1 FAKE_SYSFS_ROOT="$sysfs_dir" \
        start_fake logind fake_logind.py org.freedesktop.login1
    qs_command=(env MAO_SHELL_SYSFS_ROOT="$sysfs_dir" "${qs_command[@]:1}")
    log "fake power: echo 'battery 12 2 900' > $work_dir/upower.in (or 'ac true', 'battery 60 1 1800', 'no-battery'); backlight in $sysfs_dir"
fi
if [[ $fake_updates -eq 1 ]]; then
    updates_dir="$work_dir/updates"
    mkdir -p "$updates_dir/bin" "$updates_dir/cache/mao-shell"
    for tool in checkupdates yay sudo; do ln -s "$repo_root/tests/integration/lib/fake-update-tool" "$updates_dir/bin/$tool"; done
    cp "${XDG_CACHE_HOME:-$HOME/.cache}/mao-shell/wallust.json" "$updates_dir/cache/mao-shell/" 2>/dev/null || true
    printf '%s\n' "linux 6.1-1 -> 6.2-1" "mesa 1:25.0-1 -> 1:25.1-1" "a-package-with-a-rather-long-name 1.0.0.r120.gabcdef-1 -> 1.0.0.r124.g123456-1" >"$updates_dir/checkupdates.list"
    printf '%s\n' "brave-bin 1:1.0-1 -> 1:1.1-1 [7d4h]" "yay 12.0-1 -> 12.1-1 [5h]" >"$updates_dir/yay.list"
    echo updates | tee "$updates_dir/checkupdates.mode" >"$updates_dir/yay.mode"
    : >"$updates_dir/pacman.log"
    qs_command=(env PATH="$updates_dir/bin:$PATH" XDG_CACHE_HOME="$updates_dir/cache" MAO_SHELL_PACMAN_LOG="$updates_dir/pacman.log"
        MAO_SHELL_TEST_FAKE_DIR="$updates_dir" "${qs_command[@]:1}")
    log "fake update tools: $updates_dir"
fi
weather_dir="$work_dir/weather"
if [[ $fake_weather -eq 1 ]]; then
    mkdir -p "$weather_dir"
    mkfifo "$work_dir/weather.in"
    python3 "$repo_root/tests/integration/lib/fake_weather_server.py" <>"$work_dir/weather.in" >"$work_dir/weather.out" 2>&1 &
    weather_pid=$!
    for _ in $(seq 1 50); do grep -q '^port ' "$work_dir/weather.out" && break; sleep 0.1; done
    weather_url="http://127.0.0.1:$(sed -n 's/^port //p' "$work_dir/weather.out")"
    [[ "$weather_url" != "http://127.0.0.1:" ]] || fail "the fake weather server did not start (see $work_dir/weather.out)"
    qs_command=(env MAO_SHELL_TEST_WEATHER_URL="$weather_url" MAO_SHELL_WEATHER_CACHE_DIR="$weather_dir" "${qs_command[@]:1}")
    log "fake weather server: $weather_url; commands: echo 'forecast fail' > $work_dir/weather.in"
elif [[ $real_weather -eq 1 ]]; then
    mkdir -p "$weather_dir"
    qs_command=(env MAO_SHELL_WEATHER_CACHE_DIR="$weather_dir" "${qs_command[@]:1}")
    log "real weather requests (ipwho.is, Open-Meteo), cache in $weather_dir"
else
    qs_command=(env MAO_SHELL_TEST_WEATHER_URL="http://127.0.0.1:1" "${qs_command[@]:1}")
fi
if [[ $fake_bluetooth -eq 1 ]]; then
    DBUS_SYSTEM_BUS_ADDRESS="$system_bus" MAO_SHELL_TEST_PRIVATE_BUS=1 start_fake bluez fake_bluez.py org.bluez
    for command in "adapter hci0" "device hci0 02:00:00:00:00:01 audio-headset true Cascos de prueba" \
        "device hci0 02:00:00:00:00:02 input-gaming true Mando de prueba" "battery 02:00:00:00:00:02 70" \
        "connected 02:00:00:00:00:02 true" "device hci0 02:00:00:00:00:03 input-mouse true Ratón apagado" \
        "connecting 02:00:00:00:00:03 fail" \
        "nearby 02:00:00:00:00:11 audio-headphones Sin código" "nearby 02:00:00:00:00:12 phone Teléfono (comparar)" \
        "pairing 02:00:00:00:00:12 confirm" "nearby 02:00:00:00:00:13 input-keyboard Teclado (código en pantalla)" \
        "pairing 02:00:00:00:00:13 show-passkey" "nearby 02:00:00:00:00:14 audio-card Altavoz (PIN 0000)" \
        "pairing 02:00:00:00:00:14 pin" "nearby 02:00:00:00:00:15 computer Ordenador (número 654321)" \
        "pairing 02:00:00:00:00:15 passkey"; do
        fake bluez "$command"
    done
    log "fake BlueZ: the keyboard's code is accepted with: echo 'typed 02:00:00:00:00:13' > $work_dir/bluez.in"
fi
if [[ $private_bus -eq 1 ]]; then
    # Minimal session bus: no service directories, so nothing can be
    # bus-activated on it (no second notification daemon, for example). The
    # socket lives in the log directory, which is short enough for a socket path.
    cat >"$bus_config" <<EOF
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>session</type>
  <listen>unix:dir=$work_dir</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
EOF
    dbus-run-session --config-file="$bus_config" -- env "${qs_unset[@]}" "${qs_command[@]}" >"$qs_log" 2>&1 &
    bus_pid=$!
    for ((i = 0; i < startup_timeout * 10; i++)); do
        qs_pid="$(pgrep -x -P "$bus_pid" qs || true)"
        [[ -n "$qs_pid" ]] && break
        kill -0 "$bus_pid" 2>/dev/null || break
        sleep 0.1
    done
    [[ -n "$qs_pid" ]] || fail "quickshell did not start under dbus-run-session (see $qs_log)"
    private_bus_address="$(tr '\0' '\n' <"/proc/$qs_pid/environ" | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p')"
    [[ -n "$private_bus_address" && "$private_bus_address" != "$user_bus" ]] \
        || fail "private bus: quickshell is not on a separate bus (address '${private_bus_address}')"
    log "private session bus: $private_bus_address"
else
    env "${qs_unset[@]}" "${qs_command[@]}" >"$qs_log" 2>&1 &
    qs_pid=$!
fi

loaded=0
for ((i = 0; i < startup_timeout; i++)); do
    if grep -q "Configuration Loaded" "$qs_log"; then loaded=1; break; fi
    kill -0 "$qs_pid" 2>/dev/null || break
    sleep 1
done
if [[ $loaded -eq 0 ]]; then
    grep "ERROR" "$qs_log" >&2 || true
    fail "quickshell did not report 'Configuration Loaded' (see $qs_log)"
fi
log "quickshell pid $qs_pid: configuration loaded"

# start_player NAME DESKTOP_ENTRY COMMAND...: a fake player; its commands can be
# sent later to $work_dir/player-NAME.in.
start_player() {
    local name="$1" entry="$2" fd; shift 2
    mkfifo "$work_dir/player-$name.in"
    DBUS_SESSION_BUS_ADDRESS="$private_bus_address" MAO_SHELL_TEST_PRIVATE_BUS=1 \
        python3 "$repo_root/tests/integration/lib/mpris_player.py" "$name" "$entry" <>"$work_dir/player-$name.in" >"$work_dir/player-$name.out" 2>&1 &
    player_pids+=($!)
    wait_for "fake player $name" grep -q owned "$work_dir/player-$name.out"
    exec {fd}<>"$work_dir/player-$name.in"
    printf '%s\n' "$@" >&"$fd"
}

if [[ $fake_media -eq 1 ]]; then
    # A cover larger than it is ever shown.
    python3 - "$work_dir/cover.png" <<'PY'
import struct, sys, zlib
n = 1200
rows = b"".join(b"\0" + bytes(c for x in range(n) for c in (x * 255 // n, y * 255 // n, 160)) for y in range(n))
def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
open(sys.argv[1], "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">2I5B", n, n, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))
PY
    start_player one kitty "track Una canción de prueba|Artista de prueba|file://$work_dir/cover.png" "can CanRaise true" "position 45" "state Playing"
    start_player two mao-test-two "track Sin carátula|Otro artista|file://$work_dir/missing.png" "can CanGoNext false" "can CanSeek false"
    log "fake players: one and two; send commands with: echo 'state Paused' > $work_dir/player-one.in"
fi

# start_tray_item NAME [pixmap]: a fake tray item; its commands
# (tests/integration/lib/fake_tray_item.py) can be sent later to
# $work_dir/tray-NAME.in.
start_tray_item() {
    local name="$1"
    mkfifo "$work_dir/tray-$name.in"
    DBUS_SESSION_BUS_ADDRESS="$private_bus_address" MAO_SHELL_TEST_PRIVATE_BUS=1 \
        python3 "$repo_root/tests/integration/lib/fake_tray_item.py" "$@" <>"$work_dir/tray-$name.in" >"$work_dir/tray-$name.out" 2>&1 &
    player_pids+=($!)
    wait_for "fake tray item $name" grep -q registered "$work_dir/tray-$name.out"
}

if [[ $fake_tray -eq 1 ]]; then
    start_tray_item one
    start_tray_item two pixmap
    log "fake tray items: one and two; send commands with: echo 'status NeedsAttention' > $work_dir/tray-one.in"
fi

# --- Interactive mode ----------------------------------------------------------

if [[ -z "$check_seconds" ]]; then
    log "running; close the nested Hyprland window or press Ctrl+C to stop"
    log "follow the shell log with: tail -f $qs_log"
    log "keys in the window: F1 launcher, F2 power menu, F3 dashboard, F4 wallpapers"
    log "wallpapers: colours into $work_dir/palette.json, log in $work_dir/wallpaper-colors.log"
    log "IPC from another terminal: qs ipc --pid $qs_pid call panels toggle power-menu \"\""
    log "virtual outputs (nested only): hyprctl -i $instance_sig output create headless NAME | output remove NAME"
    wait "$hypr_pid" || true
    hypr_pid=""
    success=1
    exit 0
fi

# --- Check mode -----------------------------------------------------------------

sleep "$check_seconds"
kill -0 "$qs_pid" 2>/dev/null || fail "quickshell exited during the ${check_seconds}s check (see $qs_log)"
kill -0 "$hypr_pid" 2>/dev/null || fail "nested Hyprland exited during the check (see $hypr_log)"

# Any warning or error fails the check, except known noise that does not come
# from mao-shell (docs/validation/VALIDATION_STRATEGY.md §6).
known_noise='WARN qt\.qpa\.services: Failed to register with host portal|WARN qt\.qpa\.wayland\.textinput: .*QWaylandTextInputv3::(disable|enable)Surface|WARN scene: QML Image at \S+/CoverArt\.qml'
# Arch updated Qt without rebuilding Quickshell: the package's matter, shown
# but not a failure of mao-shell.
known_noise+='|WARN: .*Quickshell was built against Qt [0-9.]+ but the system has updated'
grep -E 'Quickshell was built against Qt' "$qs_log" | sed 's/^/[run-nested] note: /' >&2 || true
# The private bus has no desktop portal, so Qt's theme lookup gets no answer.
[[ $private_bus -eq 1 ]] && known_noise+='|WARN qt\.qpa\.theme\.gnome: dbus reply error: .*org\.freedesktop\.portal\.Desktop'
# The fake system bus has no logind, and only the fakes asked for.
[[ $fake_network -eq 1 || $fake_bluetooth -eq 1 || $fake_power -eq 1 ]] && known_noise+='|WARN mao\.core\.command: can '
[[ ($fake_network -eq 1 || $fake_power -eq 1) && $fake_bluetooth -eq 0 ]] && known_noise+='|WARN quickshell\.dbus\.objectmanager: .*org\.bluez|WARN mao\.services\.bluetooth: '
[[ ($fake_bluetooth -eq 1 || $fake_power -eq 1) && $fake_network -eq 0 ]] && known_noise+='|quickshell\.network: Network will not work|WARN mao\.services\.network: NetworkManager is not available'
# Weather requests sent to the closed local port fail on purpose.
[[ $fake_weather -eq 0 && $real_weather -eq 0 ]] && known_noise+='|WARN mao\.core\.command: weather: failed \(exit 7\): curl: \(7\) Failed to connect to 127\.0\.0\.1|WARN mao\.services\.weather: forecast request failed'
problems="$(grep -E ' (WARN|ERROR|CRIT|FATAL)( |:)' "$qs_log" | grep -Ev "$known_noise" || true)"
if [[ -n "$problems" ]]; then
    printf '%s\n' "$problems" >&2
    fail "quickshell log contains warnings or errors (see $qs_log)"
fi

if [[ -n "$dev_module" ]]; then
    grep -qE 'module "dev(@[^"]+)?" active' "$qs_log" || fail "development module $dev_module did not become active (see $qs_log)"
fi

# Hotplug test: every hyprctl call targets the nested instance explicitly.
nested_hyprctl() { hyprctl -i "$instance_sig" "$@"; }
screens_ipc() { qs ipc --pid "$qs_pid" call screens "$@"; }

# With a screen development module, its active instances must match the
# screens: one "dev@<screen>" per screen scope.
check_dev_instances() {
    [[ -n "$dev_module" && "$dev_module_kind" == screen ]] || return 0
    local expected actual
    for ((i = 0; i < hotplug_timeout; i++)); do
        expected="$(screens_ipc list | jq -c '[.[].name | "dev@" + .] | sort')"
        actual="$(qs ipc --pid "$qs_pid" call modules list | jq -c '[.[] | select(.status == "active" and (.name | startswith("dev@"))) | .name] | sort')"
        [[ "$expected" == "$actual" ]] && { log "hotplug: development module instances $actual"; return 0; }
        sleep 1
    done
    fail "hotplug: development module instances $actual do not match screens $expected"
}

# wait_screens DESCRIPTION JQ_FILTER: retry until the filter is true for the
# shell's screen list.
wait_screens() {
    local description="$1" filter="$2" list=""
    for ((i = 0; i < hotplug_timeout; i++)); do
        list="$(screens_ipc list 2>/dev/null || true)"
        if jq -e "$filter" <<<"$list" >/dev/null 2>&1; then
            log "hotplug: $description"
            return 0
        fi
        sleep 1
    done
    fail "hotplug: $description did not happen within ${hotplug_timeout}s (screens: ${list:-no answer})"
}

# Private bus: the shell has no connection on the user's bus, and every name
# it owns is on the private bus only.
if [[ $private_bus -eq 1 ]]; then
    on_user="$(busctl --user list --json=short --no-pager | jq -c --argjson pid "$qs_pid" '[.[] | select(.pid == $pid) | .name]')"
    [[ "$on_user" == "[]" ]] || fail "private bus: quickshell has connections on the user's bus: $on_user"
    on_private="$(busctl --address="$private_bus_address" list --json=short --no-pager | jq -c --argjson pid "$qs_pid" '[.[] | select(.pid == $pid) | .name]')"
    [[ "$on_private" != "[]" ]] || fail "private bus: quickshell has no connection on the private bus"
    owned="$(jq -c '[.[] | select(startswith(":") | not)]' <<<"$on_private")"
    log "private bus: quickshell names on the private bus $on_private, on the user's bus $on_user"
    for name in $(jq -r '.[]' <<<"$owned"); do
        owner_pid="$(busctl --user list --json=short --no-pager | jq -r --arg n "$name" '.[] | select(.name == $n) | .pid // empty')"
        [[ "$owner_pid" != "$qs_pid" ]] || fail "private bus: $name is owned by quickshell on the user's bus"
        log "private bus: $name owned by quickshell on the private bus only (user's bus owner pid: ${owner_pid:-none})"
    done
fi

if [[ $hotplug -eq 1 ]]; then
    initial="$(screens_ipc count)" || fail "hotplug: qs ipc call screens count failed"
    [[ "$initial" =~ ^[0-9]+$ && "$initial" -ge 1 ]] || fail "hotplug: unexpected initial screen count '$initial'"
    log "hotplug: $initial screen scope(s) at start"

    # Several cycles, so a scope that is not destroyed would show up as a
    # growing count. The scale change runs in the first cycle only.
    for ((cycle = 1; cycle <= hotplug_cycles; cycle++)); do
        [[ "$(nested_hyprctl output create headless "$hotplug_output")" == "ok" ]] || fail "hotplug: could not create $hotplug_output"
        wait_screens "cycle $cycle: $hotplug_output added" \
            "length == $((initial + 1)) and any(.[]; .name == \"$hotplug_output\" and .width > 0)"
        check_dev_instances

        if [[ $cycle -eq 1 ]]; then
            [[ "$(nested_hyprctl eval "hl.monitor({ output = \"$hotplug_output\", mode = \"1920x1080\", position = \"auto\", scale = 1.5 })")" == "ok" ]] \
                || fail "hotplug: could not change the scale of $hotplug_output"
            # Logical size follows the exact scale; Qt's devicePixelRatio is the
            # scale rounded up to an integer (docs/validation/VALIDATION_STRATEGY.md §7).
            wait_screens "cycle $cycle: $hotplug_output at scale 1.5: logical size 1280x720, device pixel ratio 2" \
                "any(.[]; .name == \"$hotplug_output\" and .width == 1280 and .height == 720 and .devicePixelRatio == 2)"
        fi

        [[ "$(nested_hyprctl output remove "$hotplug_output")" == "ok" ]] || fail "hotplug: could not remove $hotplug_output"
        wait_screens "cycle $cycle: $hotplug_output removed" "length == $initial and all(.[]; .name != \"$hotplug_output\")"
        check_dev_instances
    done

    added="$(grep -c "screen \"$hotplug_output\" added" "$qs_log" || true)"
    removed="$(grep -c "screen \"$hotplug_output\" removed" "$qs_log" || true)"
    [[ "$added" -eq $hotplug_cycles && "$removed" -eq $hotplug_cycles ]] \
        || fail "hotplug: expected $hotplug_cycles added and removed log lines for $hotplug_output, got $added and $removed"
fi

# Re-check the log: the hotplug test and any screenshot happen after the first check.
problems="$(grep -E ' (WARN|ERROR|CRIT|FATAL)( |:)' "$qs_log" | grep -Ev "$known_noise" || true)"
if [[ -n "$problems" ]]; then
    printf '%s\n' "$problems" >&2
    fail "quickshell log contains warnings or errors (see $qs_log)"
fi

if [[ -n "$screenshot" ]]; then
    WAYLAND_DISPLAY="$nested_socket" grim "$screenshot" || fail "grim could not capture the nested output"
    log "screenshot: $screenshot"
fi

qs kill --pid "$qs_pid" >/dev/null 2>&1 || fail "qs kill --pid $qs_pid failed"
for ((i = 0; i < stop_timeout; i++)); do
    kill -0 "$qs_pid" 2>/dev/null || break
    sleep 1
done
kill -0 "$qs_pid" 2>/dev/null && fail "quickshell did not exit after qs kill"
wait "$qs_pid" 2>/dev/null || true
qs_pid=""
if [[ -n "$bus_pid" ]]; then
    stop_pid "$bus_pid" "dbus-run-session" || fail "dbus-run-session did not stop"
    wait "$bus_pid" 2>/dev/null || true
    bus_pid=""
fi
grep -q "Exiting due to IPC request" "$qs_log" || fail "quickshell did not report a clean IPC shutdown (see $qs_log)"
log "quickshell stopped cleanly"

stop_pid "$hypr_pid" "nested Hyprland" || fail "nested Hyprland did not stop"
wait "$hypr_pid" 2>/dev/null || true
hypr_pid=""
log "nested Hyprland stopped"

success=1
log "PASS: loaded, ran ${check_seconds}s without QML errors, stopped cleanly"
