# Changelog

Only implemented, meaningful changes are recorded here, newest first.

## Unreleased

- Audio and media: speaker and microphone in the top bar, where a click mutes, and a dashboard with a volume dial, microphone level and device selection. The active player shows its cover, application icon, title, artist and play/pause, and a dashboard with the time played, seeking when the player allows it, the controls it supports and player selection. A chosen player stays active until it closes or another one starts playing. A click on the large cover shows the application, when it allows it.
- Panels stay open while a drag that started inside them goes on.
- Development: `run-nested.sh --fake-media` runs with a private PipeWire and fake players.
- Performance: CPU, RAM and GPU use in the top bar, and a dashboard on hover with use per core, temperatures, memory, video memory and fans. Metrics without a sensor are hidden, and nothing is polled while the bar is hidden or retracted.
- Power menu: suspend, log out, restart and shut down, through logind and Hyprland. All but suspend ask for confirmation. Only the actions the system allows are offered, and a refusal is explained in the menu. The nested development session never executes them.
- Launcher: opens on the focused monitor with the applications at once, most used first, and filters as you type by name, description and keywords, ignoring accents. Arrows, Page Up/Down, Enter, Escape and the mouse work. Terminal applications use the detected terminal or `applications.terminal`. Usage counts stay in `~/.local/state/mao-shell/usage.json` and can be turned off with `usage.enabled`. The width is `launcher.widthPercent`.
- Surfaces: full-screen overlays, a lateral panel with sidebar and up to two subpanels, and a confirmation dialog whose focus starts on Cancel for destructive actions. Escape, clicks outside and focus return work the same in all of them, one is open at a time, and they close when their monitor is removed. Panels opened without a monitor now use the focused one.
- Icons and controls: our own set of 69 SVG icons coloured by the theme, and toggle, slider, circular dial, text field and scrollable list components, with keyboard use and visible focus. Controls show the reported state and only request changes. Icons can be replaced with files in `~/.config/mao-shell/icons/`, and the base icons can always be restored without deleting them.
- Translations: Spanish and English texts in `translations/`, following the system language with Spanish as fallback, or the new `language` setting, live. Dates use the matching locale. Missing texts fall back and are logged once.

## 0.3.0 — 2026-12-02

Phase 3 (System Integrations).

- Milestone: Phase 3 (System Integrations) completed. Process execution, workspaces and window title, system metrics, audio, media, network, Bluetooth, notifications and update checks are in place and validated. The notification server stays disabled in the real session until the production switch.
- Update checks: official repository updates through `checkupdates` and AUR updates through `yay -Qua`, without root, every three hours. A package in both lists is counted once. AUR packages show yay's age. The last result is cached, so a restart does not check again early. A failed check keeps the last valid result, is flagged and is retried after 15 minutes, with backoff. Missing tools are reported as unavailable, not as failures. Tests use fake tools in a closed `PATH`.
- Notification server: notifications with app, summary, body, urgency, icon, image and actions. Expiry follows the spec: normal notifications last 5 s, critical ones 10 s, the application's timeout is honoured, and `0` never expires. Replacement, dismissal, actions and a bounded history of 100 with unread count are supported. It runs only on a private session bus, and only when nobody else owns the name. In the real session it stays disabled until the production switch, so dunst keeps working. Summaries and bodies are never logged.
- Bluetooth service: adapter power, rfkill and discovery state, and paired and connected devices with type and battery, through `Quickshell.Bluetooth` and BlueZ, live. Power, connect and disconnect requests are validated first (pairing comes with Phase 4). Without BlueZ the status is `unavailable`. Device names and addresses are not logged. Integration tests use a fake BlueZ on a private system bus.
- Network addresses: IPv4 and IPv6 addresses per interface, including VPN interfaces such as Tailscale, and on the primary connection, read with `ip -j address` and updated on `ip monitor address` events, with no polling. A new core `CommandStream` runs long-running commands line by line, with the same validation as `CommandRunner` and restarts with backoff. Addresses are never logged. Tests run in an isolated network namespace with dummy interfaces.
- Network service: connectivity, Ethernet and Wi-Fi devices, the primary connection (type, name, Wi-Fi signal, link speed) and the Wi-Fi state through `Quickshell.Networking` with NetworkManager, read-only and live. Without NetworkManager the status is `unavailable`. Network names are not logged. Integration tests use a fake NetworkManager on a private system bus, and the other headless tests no longer reach the user's system bus.
- Media service: MPRIS players with track, artist, album, cover URL, playback state and capabilities, and an active player chosen by a documented rule: playing first, then the most recent. Play, pause, toggle, next and previous are sent only when the player supports them. playerctld's proxy is not listed twice, and only local or http(s) cover URLs are kept. Integration tests use fake players on a private D-Bus, so the user's players are never controlled.
- Audio service: default output and input with volume, mute and device name through Quickshell's PipeWire integration, the device lists for selection, and requests for volume, mute and default device that PipeWire confirms. It follows changes made by other tools live, reports `unavailable` without PipeWire and reconnects when PipeWire restarts. Integration tests run against a private PipeWire and WirePlumber with test devices, so the user's audio is never touched; other headless tests no longer connect to the user's PipeWire.
- System metrics service: CPU and memory from `/proc`, NVIDIA GPU through `nvidia-smi`, and CPU, NVMe and GPU temperatures from hwmon. It polls only while something shows the values, at configurable intervals, and backs off after failures. Each metric reports its own status, so a missing `nvidia-smi` affects only the GPU.
- Bar: workspaces and active window title in the top bar's center. Workspaces show only their own monitor, with empty slots and special workspaces; states differ by shape as well as colour, and a click switches through the Hyprland service, which validates every dispatch. The title is elided to the room the bar has left, and hides when there is none or no window.
- Process execution: a shared `CommandRunner` for services runs external commands as argument arrays. It enforces a timeout, allows one run at a time, keeps output bounded and logs only a stderr excerpt. A missing program is reported once as `unavailable`, with no retry loop. Polling and backoff rules are in `DESIGN_PATTERNS.md` §9.
- Development: `run-nested.sh --private-bus` runs the shell on its own session D-Bus, so services that claim a bus name can be tested without touching the user's desktop. The check verifies that the shell has no connection on the user's bus.

## 0.2.0 — 2026-12-01

Phase 2 (Shell Foundation).

- Milestone: Phase 2 (Shell Foundation) completed. Four-bar frame on every monitor, visibility modes, widget framework with the clock, interactive button and focus ring, bar panels, keyboard access and global shortcuts are in place and validated.
- Keyboard access: a Hyprland service with global shortcuts (`mao-shell:panel-clock`, `mao-shell:panel-close`) acting on the focused monitor, Tab navigation inside pinned panels, and focus returned to the previous window on close. Proposed binds for the user's configuration are in `docs/HYPRLAND_INTEGRATION.md` and are not applied.
- Panels: a shared `PanelService` (one panel open at a time, with IPC) and bar panels drawn as tabs that grow from the bar. Hovering a widget opens its contextual panel; a click pins it, and Escape or a click outside closes it. The clock shows the full date in its panel.
- Interactive primitives: `ActionButton` (hover, pressed, focus, disabled and busy states that are not shown by colour alone, keyboard activation, Tab focus) and the shared `FocusRing` indicator.
- Bar visibility modes: each bar can be `always` visible, `autohide` (a thin line that reveals the bar on hover and reserves no space) or `hidden`, set live through `bars.<edge>.visibility`. The frame, its corners and the reserved space follow, with animated transitions (instant with reduced motion).
- Clock widget: the first bar widget, at the end of the top bar by default. It has a validated `format` setting (24-hour `HH:mm` by default, seconds when the format shows them), works on horizontal and vertical bars, and uses `SystemClock` instead of a polling timer.
- Bar widget framework: widgets are assigned to any bar and section through `bars.<edge>.widgets` in the configuration. The distribution is validated, applies live on every monitor and is persisted. Each widget loads in isolation, so a broken widget is logged and the bar keeps working. `run-nested.sh --temp-config` keeps test runs away from the user's configuration.
- Perimeter bars: the `bar` module draws the four bars of every monitor as one continuous translucent frame with rounded inner corners. Four invisible edge surfaces reserve the space (top 38 px, the rest 30 px, from theme tokens). Clicks inside the frame reach the windows below. Feature modules are now loaded from `file://` URLs so their own components resolve.
- Module registry and per-monitor hosting: modules are registered in `core/moduleRegistry.js` as `global` or `screen`. `screen` modules run once per monitor with their `ScreenScope`. `modules.disabled` in the configuration turns modules off and on live, and `qs ipc call modules list` shows their state. `run-nested.sh --dev-module-kind screen` tests per-monitor modules under hotplug.
## 0.1.0 — 2026-12-01

First tagged version: Phase 0 (Project Foundation) and Phase 1 (Core Architecture).

- Milestone: Phase 1 (Core Architecture) completed. Bootstrap and module isolation, configuration and theme services with live Wallust colours, core UI primitives and per-monitor scopes are in place and validated.
- Multi-monitor scopes: `core/ScreenScopes.qml` keeps one `ScreenScope` per connected monitor, follows hotplug and exposes live logical geometry and device pixel ratio (`qs ipc call screens list`). `scripts/run-nested.sh --hotplug` tests hotplug and scale changes with virtual outputs on the nested Hyprland, and `check.sh --runtime` runs it.
- Core UI primitives: `Surface` (`components/panels/`) and `TextLabel` (`components/text/`), styled only through theme tokens. `scripts/run-nested.sh --dev-module` loads a visual check such as `tests/visual/ComponentPreview.qml`, and `--screenshot` captures the nested output.
- Wallust integration: a mao-shell template (`config/wallust/mao-shell.json`) makes Wallust write `~/.cache/mao-shell/wallust.json`. The theme service applies it live with an animated transition (instant with reduced motion), and falls back to the built-in palette when the file is missing or invalid.
- Theme service (`services/theme/`): every semantic token of DESIGN_PATTERNS §1, computed from a Wallust-shaped palette (documented fallback for now), with guaranteed text and indicator contrast. Reduced motion and high contrast from the config apply live.
- Configuration service (`services/config/`):
  - Defaults in `config/defaults.json`; user overrides in `~/.config/mao-shell/config.json`, written only when a setting changes.
  - Validated per key. Corrupt or newer files are never overwritten.
  - Debounced atomic writes, live reload of external edits, versioning with a migration hook, and IPC access (`qs ipc call config ...`).
- Headless integration tests (`tests/integration/`) run by `scripts/check.sh`.
- Shell bootstrap: feature modules load through `core/ModuleLoader.qml`. A broken module is logged and isolated instead of stopping the shell, and module root files hot-reload. Logging uses Qt categories (`mao.*`), with debug output in development runs.
- Unit tests: `tests/` with Qt 6 `qmltestrunner`, run by `scripts/check.sh`.
- Milestone: Phase 0 (Project Foundation) completed. The entry point loads, validation is repeatable, and the structure and conventions are documented.
- Validation tooling: `scripts/check.sh` (Qt 6 qmllint, `bash -n`, ShellCheck, optional runtime check) and `scripts/run-nested.sh` (runs the shell in a nested Hyprland isolated from the user's session). Procedure in `docs/validation/VALIDATION_STRATEGY.md`.
- Specification decisions: mao-shell replaces dunst as notification server, and the lock screen is built with Quickshell `WlSessionLock` and PAM instead of hyprlock.
- Minimal Quickshell entry point (`shell.qml`) and development conventions (`DESIGN_PATTERNS.md` §21).
- Agent documentation moved to `ai_docs/` (skills now in `ai_docs/skills/`); added `CLAUDE.md` and `.claude/skills` symlink for Claude Code.
- Initial project documentation, OpenCode configuration and project skills.
