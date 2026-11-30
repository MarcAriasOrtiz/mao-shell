# Validation Strategy — mao-shell

How to check mao-shell during development. Only describes checks that exist and have been run. Methodology lives in `ai_docs/skills/project-validation/SKILL.md`.

## 1. Commands

| Command | What it checks | Touches the desktop? |
|---|---|---|
| `scripts/check.sh` | Static checks: Qt 6 `qmllint` over every `.qml` and `.js` file (warnings fail), `bash -n` and ShellCheck over every `.sh` file. | No |
| `scripts/check.sh --runtime [SECONDS]` | Static checks plus the runtime check below. Default 10 s. | Opens a nested Hyprland window for a few seconds |
| `scripts/run-nested.sh --check SECONDS` | Runtime check only: starts a nested Hyprland, runs the shell on it, waits, fails on QML errors or warnings in the log, stops both processes and checks that Quickshell exits cleanly. | Same |
| `scripts/run-nested.sh` | Interactive development session in a nested Hyprland. Stops when its window is closed or with Ctrl+C. | Same |

All scripts accept `--dry-run` and `--help`. Exit status is 0 on success and non-zero on any failure.

## 2. Tools

- **qmllint:** use `/usr/lib/qt6/bin/qmllint` (Qt 6.12). `/usr/bin/qmllint` belongs to `qt5-declarative` and cannot read Quickshell's Qt 6 type information. Override with `QMLLINT=/path`.
- **ShellCheck** and `bash -n` for scripts (`DESIGN_PATTERNS.md` §21.3).
- **jq**, used by `run-nested.sh` to read `hyprctl instances -j`.
- No packages are installed by these scripts. A missing tool is reported as a failure.

## 3. Runtime isolation

`run-nested.sh`:

1. Writes a minimal Hyprland Lua config to a new `$XDG_RUNTIME_DIR/mao-shell-dev.XXXXXX/` directory and validates it with `Hyprland --verify-config`.
2. Starts `Hyprland -c <config>` as a window in the current session. It gets its own Wayland socket (for example `wayland-2`) and instance signature.
3. Finds that instance by its PID in `hyprctl instances -j` and refuses to continue if its socket equals the user's `WAYLAND_DISPLAY`.
4. Starts `qs -n -p <repo>` with `WAYLAND_DISPLAY` and `HYPRLAND_INSTANCE_SIGNATURE` pointing to the nested instance only. `-n` prevents a duplicate dev instance.
5. Only stops the PIDs it started.

The user's Hyprland, its configuration and any running shell are not touched.

## 4. Logs and diagnostics

- `run-nested.sh` writes `hyprland.log` and `quickshell.log` to its directory under `$XDG_RUNTIME_DIR`. A successful `--check` removes them unless `--keep-logs` is passed; failures and interactive runs keep them and print the path.
- Quickshell also keeps its own log per instance, under `$XDG_RUNTIME_DIR/quickshell/by-id/<id>/log.qslog`. Read it with `qs log --pid <pid>` or `qs log -i <id>`, and follow it live with `-f`.
- More detail: `qs -v` (INFO) or `qs -vv` (DEBUG), and `--log-rules` with `QT_LOGGING_RULES` syntax.
- A QML load error appears as `ERROR: Failed to load configuration`, followed by `caused by @<file>[line:col]: <message>`.
- Logs live in `$XDG_RUNTIME_DIR` (tmpfs, cleared at logout) and are never committed. Evidence that must be kept goes to `~/.local/share/mao-shell/evidence/` (`DESIGN_PATTERNS.md` §20).

## 5. Known log noise

These lines appear in a correct run and are not failures:

- Quickshell: `WARN qt.qpa.services: Failed to register with host portal ... Connection already associated with an application ID`.
- Hyprland: `Hyprland is being launched without start-hyprland`. The nested instance is started directly on purpose, because `start-hyprland` is the session watchdog.
- Hyprland: `xkbcomp` keycode and virtual-modifier warnings.

## 6. Limitations

- The nested instance shares the user's session D-Bus. A service that claims a bus name (notification server, tray watcher) would conflict with the user's desktop. It must not be enabled in dev runs until that is isolated.
- The runtime check does not inspect visual output and uses a single nested monitor. Visual and multi-monitor checks are manual for now.
- There is no JavaScript unit-test runner yet. `.js` files are only checked by `qmllint`.
- The runtime check needs a running Wayland session, so it cannot run headless or in CI.
