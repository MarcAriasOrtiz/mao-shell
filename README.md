# mao-shell

A desktop shell for **Hyprland** on **Arch Linux**, written in QML and JavaScript on top of [Quickshell](https://quickshell.org).

mao-shell draws bars around the edges of each monitor, along with panels, a launcher and dashboards. Its colours come from your wallpaper through [Wallust](https://codeberg.org/explosion-mental/wallust). Hyprland still manages your windows. Wherever it can, mao-shell uses the services you already run (PipeWire, NetworkManager, BlueZ, UPower, MPRIS) instead of starting its own.

![mao-shell on the desktop](docs/screenshots/2026-12-24/desktop.jpg)

> **Status: in development.** The latest release is `v0.5.1` (phases 0–5: architecture, bars, system integrations, panels, and visual refinement with every setting). It can be installed for one user and updated with one command ([docs/INSTALL.md](docs/INSTALL.md)).

## Features

Everything below is covered by tests.

**Shell**
- Bars around the edges of every monitor. They follow monitor hotplug and scaling, have their own visibility modes and use a configurable widget layout.
- Workspaces, active window, clock, performance (CPU, memory, GPU, temperatures), audio, media, network, Bluetooth, updates, notifications and a system tray.
- A theme generated from the Wallust palette, with a fallback palette, reduced-motion and high-contrast options, and Spanish and English translations.

**Panels and surfaces**
- **Launcher**: search over installed applications, ranked by your usage. It also finds settings.
- **General Dashboard**: clock, calendar, weather, performance, network, devices, workspaces and quick actions.
- **Control Center**: volume and microphone, Wi-Fi, VPNs, Bluetooth and the installed settings applications. Brightness and battery appear only on hardware that has them.
- **Dashboards** for audio and media (MPRIS, with seeking), network (Wi-Fi connect and forget), Bluetooth (pairing with every kind of code), updates, weather (Open-Meteo) and notifications. Notifications have a history, Do Not Disturb and per-application rules.
- **Power menu**: suspend, log out, reboot and shut down, through logind, with confirmation.
- **Settings window**: a normal window with search. Every change is checked and saved at once.

**Design rules**
- Modules never run commands or talk to daemons themselves. Shared services own every integration, and a module that fails does not take the rest down.
- Polling runs only while something is on screen. Commands run asynchronously, as argument arrays, never as shell strings.
- Keyboard navigation and visible focus everywhere.

## Progress

Screenshots taken along the way, newest first. They come from the nested development session (`run-nested.sh` with every `--fake-*` option), so the devices, songs and networks are test data. The wallpaper of the newest ones is Hyprland's own; the colours of the whole shell come from it.

### 2026-12-24 — v0.5.0: visual refinement

| | |
|---|---|
| ![General Dashboard](docs/screenshots/2026-12-24/dashboard.jpg) | ![Control Center](docs/screenshots/2026-12-24/control.jpg) |
| General Dashboard, growing out of the bar | Control Center: quick switches, sound, network, Bluetooth, screen and battery |
| ![Launcher](docs/screenshots/2026-12-24/launcher.jpg) | ![Wallpaper selector](docs/screenshots/2026-12-24/wallpapers.jpg) |
| Launcher: applications, windows, calculator, files, clipboard, commands and settings | Wallpaper selector, with a preview on the whole screen and its palette |
| ![Media](docs/screenshots/2026-12-24/media.jpg) | ![Settings](docs/screenshots/2026-12-24/settings.jpg) |
| Media panel of the bottom bar | Settings: appearance profiles, palettes, scales and fonts |
| ![Power menu](docs/screenshots/2026-12-24/power.jpg) | |
| Power menu | |

### 2026-12-04 — Phase 4: dashboards, launcher and settings

| | |
|---|---|
| ![General Dashboard](docs/screenshots/2026-12-04/dashboard.png) | ![Media dashboard](docs/screenshots/2026-12-04/media.png) |
| General Dashboard: clock, calendar, weather, performance, network, devices and quick actions | Media: cover, seeking and every MPRIS player |
| ![Bluetooth dashboard](docs/screenshots/2026-12-04/bluetooth.png) | ![Settings window](docs/screenshots/2026-12-04/settings.png) |
| Bluetooth devices by category, with battery | Settings window with search |
| ![Launcher](docs/screenshots/2026-12-04/launcher.png) | |
| Launcher | |

## Requirements

| | |
|---|---|
| Required | Hyprland (developed on 0.57, Lua configuration), Quickshell 0.3.x, Qt 6 |
| Theme | Wallust with the mao-shell template (see below); without it a fallback palette is used |
| Optional, detected at runtime | PipeWire + WirePlumber, NetworkManager, BlueZ (`bluetoothctl` for pairing), UPower, `iproute2`, `curl` (weather), `pacman-contrib` and `yay` (updates), `nvidia-smi`, `notify-send`, `linux-wallpaperengine` (animated wallpapers from a Wallpaper Engine library) |
| Development | `python3` with PyGObject (test fakes), `dbus-daemon`, `jq`, `grim`, `shellcheck`, `qt6-declarative` (qmllint, qmltestrunner) |

A missing optional service only disables the parts that need it.

## Trying it

To install it, see [docs/INSTALL.md](docs/INSTALL.md). To only look at it, run it from the repository inside a nested Hyprland window:

```sh
git clone https://github.com/MarcAriasOrtiz/mao-shell.git
cd mao-shell
scripts/run-nested.sh --temp-config --private-bus
```

Inside the window, F1 opens the launcher, F2 the power menu and F3 the dashboard.

Use these options to try the controls without touching your real system:

| Option | What it fakes |
|---|---|
| `--temp-config` | A throw-away `~/.config/mao-shell` |
| `--private-bus` | Its own session D-Bus (tray, notifications, MPRIS) |
| `--fake-media` | A private PipeWire with test devices and two MPRIS players |
| `--fake-network` | NetworkManager with Ethernet and Wi-Fi |
| `--fake-bluetooth` | BlueZ with devices to pair |
| `--fake-power` | A laptop battery and a screen backlight |
| `--fake-weather` / `--real-weather` | A local weather server / the real services. With neither, weather requests go nowhere. |
| `--fake-updates` | Pending updates |

`scripts/run-nested.sh --help` lists every option.

> Without `--fake-media`, the audio sliders change your real volume.

### Wallust palette

mao-shell reads `~/.cache/mao-shell/wallust.json`. To have Wallust write it, copy `config/wallust/mao-shell.json` to `~/.config/wallust/templates/` and add this entry under `[templates]` in `~/.config/wallust/wallust.toml`:

```toml
mao-shell.template = 'mao-shell.json'
mao-shell.target = '~/.cache/mao-shell/wallust.json'
```

### Shortcuts

mao-shell registers global shortcuts (`mao-shell:launcher`, `mao-shell:dashboard`, `mao-shell:settings`, …) but never edits your Hyprland configuration. You bind them yourself, for example:

```lua
hl.bind(mainMod .. " + ALT + D", hl.dsp.global("mao-shell:dashboard"))
```

The full list and the proposed binds are in [docs/HYPRLAND_INTEGRATION.md](docs/HYPRLAND_INTEGRATION.md).

## Development

```sh
scripts/check.sh            # qmllint, shellcheck, unit tests and headless integration tests
scripts/check.sh --runtime  # plus a nested Hyprland run with monitor hotplug
scripts/check.sh --only qmllint,wallpaper-service  # only some checks
```

Integration tests start the shell headless, with temporary XDG directories, private D-Bus buses and fake services. They never touch your audio, network, Bluetooth or configuration.

The code is organised like this:

```text
shell.qml     entry point
core/         module loading, command runners, per-monitor scopes
services/     one owner per integration (audio, network, theme, config, …)
components/   reusable controls, panels, icons and text
modules/      bar, launcher, dashboard, control-center, settings, power-menu
config/       defaults.json, the configuration schema
translations/ es.json, en.json
tests/        unit tests (tst_*.qml) and integration tests (tests/integration)
```

The project documents describe how the work is done:

| Document | Contents |
|---|---|
| [ROADMAP.md](ROADMAP.md) | Phases and milestones |
| [TASKS.md](TASKS.md) | Tasks, status and evidence |
| [COMPONENT_SPECS.md](COMPONENT_SPECS.md) | Expected behaviour of every component |
| [DESIGN_PATTERNS.md](DESIGN_PATTERNS.md) | Architecture, service interfaces and conventions |
| [CHANGELOG.md](CHANGELOG.md) | What changed, by release |
| [AGENTS.md](AGENTS.md) | Rules for AI agents working on the repository |

Work happens on `develop`. `main` receives only tagged releases (`vX.Y.Z`; one minor version per phase).

## Roadmap

| Phase | | Status |
|---|---|---|
| 0–3 | Foundation, architecture, bars, system integrations | Released (`v0.3.0`) |
| 4 | Core user experience: panels, dashboards, launcher, settings | In progress |
| 5 | Visual refinement and customisation | Planned |
| 6 | mao Assistant | Planned |
| 7 | Reliability, compatibility and optimisation | Planned |
| 8 | Installation, maintenance and release | Planned |

## License

[MIT](LICENSE) © 2026 Marc Arias Ortiz
