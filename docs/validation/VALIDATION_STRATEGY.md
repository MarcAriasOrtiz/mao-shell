# Validation Strategy — mao-shell

How to check mao-shell during development. Only describes checks that exist and have been run. Methodology lives in `ai_docs/skills/project-validation/SKILL.md`.

## 1. Commands

| Command | What it checks | Touches the desktop? |
|---|---|---|
| `scripts/check.sh` | Static checks: Qt 6 `qmllint` over every `.qml` and `.js` file (warnings fail), `bash -n` and ShellCheck over every `.sh` file. Unit tests: `tests/**/tst_*.qml` with `qmltestrunner`, offscreen. Integration tests: `tests/integration/*.sh`, headless. | No |
| `scripts/check.sh --runtime [SECONDS]` | Static checks plus the runtime check below. Default 10 s. | Opens a nested Hyprland window for a few seconds |
| `scripts/run-nested.sh --check SECONDS` | Runtime check only. It starts a nested Hyprland, runs the shell on it in development mode, and waits. It fails on any `WARN`/`ERROR` line in the Quickshell log, except the known noise in §6, including a module that failed to load. It then stops both processes and checks that Quickshell exits cleanly. | Same |
| `scripts/run-nested.sh` | Interactive development session in a nested Hyprland. Stops when its window is closed or with Ctrl+C. | Same |
| `scripts/run-nested.sh --dev-module PATH [--dev-module-kind global\|screen]` | Also loads `PATH` (a `.qml` file relative to the repository) as a module named `dev`, through `MAO_SHELL_DEV_MODULE` and `MAO_SHELL_DEV_MODULE_KIND`. With `--check`, the run fails unless the module becomes active. With `screen` and `--hotplug`, the active `dev@<screen>` instances must match the screens after every hotplug step. Visual checks live in `tests/visual/`; test modules live in `tests/modules/`. | Same |
| `scripts/run-nested.sh --temp-config` | Gives the shell a temporary `XDG_CONFIG_HOME` inside the log directory, so settings changed during the run (`qs ipc call config set ...`) never touch `~/.config/mao-shell`. The real Wallust palette is still used. Combine it with `MAO_SHELL_DEV_WIDGET=tests/widgets/<Widget>.qml` (the environment is passed through to the shell) to try bar widgets. | Same |
| `scripts/run-nested.sh --private-bus` | Runs the shell on its own session D-Bus: `dbus-run-session` with a minimal config written to the log directory (socket there too, no service directories, so nothing can be bus-activated on it). Bus names the shell claims stay off the user's bus. It hides the real session: MPRIS players, the tray, the desktop portal and the user's notification daemon are not visible to the shell. With `--check`, the run fails if the shell has any connection on the user's bus, or owns a name there, and lists the names it owns on the private bus. Test bus-name services with `--dev-module tests/modules/BusNameProbe.qml`, which claims `org.freedesktop.Notifications` only when the shell's bus address differs from the user's. | Same |
| `scripts/run-nested.sh --fake-media` | Implies `--private-bus`. Private PipeWire with test devices (`tests/integration/lib/pipewire.sh`) and two fake MPRIS players, so audio and media controls never reach the real ones. It prints how to change them from outside. | Same |
| `scripts/run-nested.sh --fake-network` | Private system bus with `fake_networkmanager.py` (Ethernet, Wi-Fi and three networks; the password is `correct-password`), so network controls never reach the real one. BlueZ and logind are not visible. | Same |
| `scripts/run-nested.sh --fake-bluetooth` | Private system bus with `fake_bluez.py` (paired devices, and nearby ones that ask for every kind of code), so Bluetooth controls never reach the real adapter. Can be combined with `--fake-network`. | Same |
| `scripts/run-nested.sh --fake-power` | Private system bus with `fake_upower.py` (a laptop battery at 42 %, discharging) and `fake_logind.py`, and a fake backlight in a temporary sysfs tree (`MAO_SHELL_SYSFS_ROOT`), so brightness and battery never reach real ones. Can be combined with `--fake-network` and `--fake-bluetooth`. | Same |
| `scripts/run-nested.sh --fake-tray` | Implies `--private-bus`. Two fake tray items (`fake_tray_item.py`: one with an icon name and a menu with a check mark, a separator and a submenu, one drawn from pixels), so no real application is asked for anything. It prints how to change them from outside. | Same |
| `scripts/run-nested.sh --fake-weather` | A local fake server (`fake_weather_server.py`) answers for ipwho.is and Open-Meteo, with a temporary weather cache. Without this option (or `--real-weather`) weather requests go to a closed local port, so a development run never reaches the real services. | Same |
| `scripts/run-nested.sh --real-weather` | Lets the shell ask ipwho.is and Open-Meteo for real, with a temporary weather cache. Only with the user's agreement. | Same; requests leave the machine |
| `scripts/run-nested.sh --fake-updates` | Fake `checkupdates`, `yay` and `sudo` and a temporary cache, so no real check or update runs. | Same |
| `scripts/run-nested.sh --check SECONDS --hotplug` | Hotplug test on the nested Hyprland only (`hyprctl -i <nested instance>`). It adds the virtual output `MAO-TEST-1` three times and removes it each time. In the first cycle it sets scale 1.5. Through `qs ipc call screens list` it checks that a scope appears and disappears each time, and that the logical size becomes 1280x720 with device pixel ratio 2. It also checks the added and removed log lines. `check.sh --runtime` runs it. | Same |
| `scripts/run-nested.sh --check SECONDS --screenshot FILE` | Captures the nested output only (`grim` on the nested socket) into `FILE` before stopping. Store screenshots in `~/.local/share/mao-shell/evidence/`, never in the repository. | Same |

Integration tests (`tests/integration/*.sh`) run the shell headless with temporary XDG directories, an empty `PIPEWIRE_RUNTIME_DIR` and an unreachable system bus, so they never connect to the user's PipeWire, NetworkManager or BlueZ. Audio tests use `tests/integration/lib/pipewire.sh`: a private PipeWire daemon (`lib/pipewire-test.conf`, null sinks and test-tone sources, no hardware) and WirePlumber, both in the test directory with their own state and an unreachable session bus. `wpctl` and `pw-dump` are run against that daemon only, and the test checks that the user's WirePlumber state is unchanged.

Media tests use `tests/integration/lib/dbus.sh`, a private session D-Bus that has a minimal config, keeps its socket in the test directory and has no service directories. They also use `lib/mpris_player.py`, a fake MPRIS player that needs `python-gobject`. It refuses to start unless `MAO_SHELL_TEST_PRIVATE_BUS=1` is set and its bus is not the user's. The user's players are never seen or controlled by tests.

Network tests use `start_private_system_bus` from the same file: a second private bus that the shell gets as its system bus (`DBUS_SYSTEM_BUS_ADDRESS`). `lib/fake_networkmanager.py` owns `org.freedesktop.NetworkManager` on it and implements what `Quickshell.Networking` reads: the manager, Ethernet and Wi-Fi devices, access points, active connections and profiles. Commands on its stdin connect, disconnect, add and remove devices and change signal strength. It refuses to start without `MAO_SHELL_TEST_PRIVATE_BUS=1`, or on the real system bus. The test checks that the user's NetworkManager state, read with `nmcli`, is unchanged.

Bluetooth tests use the same private system bus with `lib/fake_bluez.py`, which owns `org.bluez` and implements the object manager, `Adapter1`, `Device1` and `Battery1`. It prints every method call and property write it receives, so a test can check that refused requests never reached it. The test checks that the user's adapter state, read with `bluetoothctl`, is unchanged. Fake services are started and driven through `lib/fakes.sh` (`start_fake`, `fake`, `stop_fake`).

Notification tests run the shell on a private session bus, with `MAO_SHELL_PRIVATE_BUS=1` and the user's bus address in `MAO_SHELL_USER_BUS`, as `run-nested.sh --private-bus` does. `notify-send` and `gdbus` act as clients. `lib/name_holder.py` stands in for another notification daemon owning the name. The test checks that the owner of the name on the user's bus is unchanged.

Update tests give the shell a closed `PATH` with only `qs`, `sh` and `lib/fake-update-tool`, linked as `checkupdates` and `yay`. The real tools cannot be reached, and missing tools are simulated by removing a link. The fake refuses to run without `MAO_SHELL_TEST_FAKE_DIR`.

Address tests (`network-addresses.sh`) re-run themselves inside `unshare -rn`: a user and network namespace with only loopback, where they create `dummy` interfaces and addresses. The user's interfaces are not visible there and cannot be changed. They need unprivileged user namespaces; without them the test fails with that reason.

All scripts accept `--dry-run` and `--help`. Exit status is 0 on success and non-zero on any failure.

## 2. Tools

- **qmllint:** use `/usr/lib/qt6/bin/qmllint` (Qt 6.12). `/usr/bin/qmllint` belongs to `qt5-declarative` and cannot read Quickshell's Qt 6 type information. Override with `QMLLINT=/path`.
  - qmllint cannot resolve Quickshell's `import qs.<dir>` by itself. `check.sh` generates the same layout as Quickshell's tooling VFS in a temporary directory: a `qs/<dir>/qmldir` file for each importable directory, `singleton` for files with `pragma Singleton`, and symlinks to the sources. It passes that directory with `-I` and removes it afterwards.
- **ShellCheck** and `bash -n` for scripts (`DESIGN_PATTERNS.md` §21.3).
- **jq**, used by `run-nested.sh` to read `hyprctl instances -j`.
- No packages are installed by these scripts. A missing tool is reported as a failure.

## 3. Unit tests

- **Runner:** Qt 6 `qmltestrunner` (`/usr/lib/qt6/bin/qmltestrunner`, override with `QMLTESTRUNNER`), with `QT_QPA_PLATFORM=offscreen` so no window is opened. `check.sh` runs `qmltestrunner -silent -input tests/`, which finds `tst_*.qml` recursively. Any failure makes `check.sh` exit 1.
- **What can be tested:** pure JavaScript logic in `.js` files (`.pragma library`) and plain QtQuick objects. `qmltestrunner` cannot import `Quickshell` (`module "Quickshell" plugin "quickshell-coreplugin" not found`), because Quickshell's types only exist inside the `qs` binary. Service logic that needs tests therefore lives in a `.js` file next to the service, and the QML service only wires it to Quickshell (`DESIGN_PATTERNS.md` §21.2). Quickshell-dependent behaviour is covered by the runtime check.
- **Layout:** tests mirror the code they cover: `tests/services/config/tst_configLogic.qml` tests `services/config/configLogic.js`. Import the code by relative path, for example `import "../../../services/config/configLogic.js" as Logic`. `tests/tst_harness.qml` checks the runner itself.
- **Adding a test:** create `tst_<name>.qml` with a `TestCase` whose functions start with `test_`, then run `scripts/check.sh`. To run only the tests: `QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests`.
- Tests must not read or write the user's files. Logic receives data as arguments; file access stays in the QML service.

### Integration tests

- `tests/integration/*.sh` run the real shell headless: `qs -p <repo>` with `QT_QPA_PLATFORM=offscreen`, with `WAYLAND_DISPLAY` and `HYPRLAND_INSTANCE_SIGNATURE` unset and with temporary `XDG_CONFIG_HOME` and `XDG_CACHE_HOME`. Every test also fails if the user's own `~/.config/mao-shell` or `~/.cache/mao-shell` appears during the run. They drive services through their IPC handlers (`qs ipc --pid <pid> call <target> ...`) and check results and written files. No window is opened, and the user's configuration is never read or written.
- `check.sh` runs every script there. Each prints `ok`/`FAIL` lines, exits non-zero on any failure, and keeps its temporary directory (with the Quickshell log) for inspection when it fails.
- Use them for Quickshell-dependent service behaviour that unit tests cannot load.
- Headless runs have no `PanelWindow` backend, so modules with layer-shell surfaces (the bar) report `failed` there. This is expected, and `module-hosting.sh` checks that the failure is isolated.
- Shared helpers are in `tests/integration/lib/common.sh`: `start_shell [NAME=value...]` (extra environment, for example a development module), `stop_shell`, `ipc`, `expect`, `check`, `wait_for`, `section` and `finish`.
- `qs ipc` parses an argument that starts with `[` as a list. Pass JSON arrays with a leading space, for example `qs ipc call config set modules.disabled ' ["dev"]'`. A new test sets `TEST_NAME`, sources the file, calls `start_shell`, and ends with `finish`. Only scripts directly in `tests/integration/` are run as tests.

## 4. Runtime isolation

`run-nested.sh`:

1. Writes a minimal Hyprland Lua config to a new `$XDG_RUNTIME_DIR/mao-shell-dev.XXXXXX/` directory and validates it with `Hyprland --verify-config`.
2. Starts `Hyprland -c <config>` as a window in the current session. It gets its own Wayland socket (for example `wayland-2`) and instance signature.
3. Finds that instance by its PID in `hyprctl instances -j` and refuses to continue if its socket equals the user's `WAYLAND_DISPLAY`. It then waits until the instance has a real output. The nested Hyprland can come up with only its invisible `FALLBACK` placeholder monitor; the shell is not started then, and the run fails if no real output appears.
4. Starts `qs -n --log-rules "mao.*.debug=true" -p <repo>` with `WAYLAND_DISPLAY` and `HYPRLAND_INSTANCE_SIGNATURE` pointing to the nested instance only. `-n` prevents a duplicate dev instance. The log rule is development mode (`DESIGN_PATTERNS.md` §21.6).
5. Only stops the PIDs it started.

The nested config also contains the layer blur rule for `mao-shell-frame`. Manual checks in an interactive session use the nested instance only, and the Lua dispatcher syntax:
- `hyprctl -i <instance> dispatch 'hl.dsp.exec_cmd("kitty")'` opens a window;
- `hyprctl -i <instance> dispatch 'hl.dsp.cursor.move({ x = 400, y = 600 })'` moves the pointer. These warps do not change keyboard focus, so they cannot prove where pointer input lands.
- `hyprctl -i <instance> dispatch 'hl.dsp.send_shortcut({ mods = "", key = "Return", window = "address:0x..." })'` sends a key to one nested window, which is how keyboard behaviour is driven.
- `grim` on the nested socket waits for a new frame. If it hangs, generate damage while it waits (move the cursor), and always run it with `timeout`.

The user's Hyprland, its configuration and any running shell are not touched.

## 5. Logs and diagnostics

- `run-nested.sh` writes `hyprland.log` and `quickshell.log` to its directory under `$XDG_RUNTIME_DIR`. A successful `--check` removes them unless `--keep-logs` is passed; failures and interactive runs keep them and print the path.
- Quickshell also keeps its own log per instance, under `$XDG_RUNTIME_DIR/quickshell/by-id/<id>/log.qslog`. Read it with `qs log --pid <pid>` or `qs log -i <id>`, and follow it live with `-f`.
- More detail: `qs -v` (INFO) or `qs -vv` (DEBUG), and `--log-rules` with `QT_LOGGING_RULES` syntax.
- A QML load error in `shell.qml` or anything it imports appears as `ERROR: Failed to load configuration`, followed by `caused by @<file>[line:col]: <message>`, and the shell does not start.
- A feature module that fails appears as `WARN mao.core.modules: module "<name>" failed: <file>:<line>:<col>: <message>`, and the rest of the shell keeps running.
- Hot reload: editing `shell.qml`, anything it imports, or a module's root file triggers `INFO: Reloading configuration...` followed by `Configuration Loaded`. A module root file change is logged first as `module "<name>" changed, reloading`. Other files inside a module are not watched (`DESIGN_PATTERNS.md` §7, Module loading).
- Logs live in `$XDG_RUNTIME_DIR` (tmpfs, cleared at logout) and are never committed. Evidence that must be kept goes to `~/.local/share/mao-shell/evidence/` (`DESIGN_PATTERNS.md` §20).

## 6. Known log noise

These lines appear in a correct run and are not failures:

- Quickshell: `WARN qt.qpa.services: Failed to register with host portal ... Connection already associated with an application ID`.
- Quickshell: `WARN qt.qpa.wayland.textinput: ... QWaylandTextInputv3::disableSurface(...) Trying to disable ... but 0x0 is focused`. Qt's Wayland text-input client logs it when keyboard focus moves between shell windows that have no text input. `enableSurface(...) Trying to enable ... but ... has focus` is the same when a text field is reopened (P4-004).
- Quickshell: `WARN scene: QML Image at .../CoverArt.qml: ...`. Qt logs it when a player announces a cover that cannot be loaded; the fallback icon is shown (P4-009).
- Quickshell, with `--private-bus` only: `WARN qt.qpa.theme.gnome: dbus reply error: ... org.freedesktop.portal.Desktop was not provided by any .service files`. The private bus has no desktop portal.
- Quickshell, headless integration tests only: `ERROR quickshell.service.pipewire.loop: Failed to connect pipewire context. Errno: 112`. The shell is kept away from the user's PipeWire on purpose; `finish` in `lib/common.sh` ignores this line.
- Quickshell, headless integration tests only: `CRIT quickshell.network: Network will not work. Could not find an available backend.` The shell's system bus is unreachable on purpose, or has no NetworkManager; `finish` ignores this line.
- Quickshell: `WARN: Quickshell was built against Qt ... but the system has updated to Qt ...`. Arch updated Qt before rebuilding the package; `run-nested.sh` shows it as a note.
- Hyprland: `Hyprland is being launched without start-hyprland`. The nested instance is started directly on purpose, because `start-hyprland` is the session watchdog.
- Hyprland: `xkbcomp` keycode and virtual-modifier warnings.

## 7. Limitations

- Without `--private-bus` the shell shares the user's session D-Bus. A service that claims a bus name (notification server, tray watcher) is only enabled in dev runs with `--private-bus`. With it, services that need the real session (MPRIS, tray, portal) see nothing.
- The runtime check does not inspect visual output. `--screenshot` captures the output, but judging it is manual.
- Hotplug is tested with headless virtual outputs in the nested Hyprland. Physical monitors, and surfaces placed on them, are checked manually.
- Qt reports an integer `devicePixelRatio` per screen: Hyprland advertises a fractional scale rounded up (1.5 → 2), and Qt applies the exact fractional scale to each window separately. The logical geometry is exact.
- Unit tests cannot load Quickshell types; Quickshell-dependent behaviour is only covered by the runtime check.
- The runtime check needs a running Wayland session, so it cannot run headless or in CI.
- `run-nested.sh` runs the shell with the user's real XDG directories, so the development shell shows the real Wallust palette. As a side effect, the theme service creates the empty directory `~/.cache/mao-shell/` (P1-005).
