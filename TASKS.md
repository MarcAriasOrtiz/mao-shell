# mao-shell — Development Tasks

> Central task tracking document for the incremental development of mao-shell.

## 1. Purpose

This document tracks actionable development work, dependencies, priorities, validation requirements and task completion.

It works together with `ROADMAP.md`:

- `ROADMAP.md` defines the project's development direction and major milestones.
- `TASKS.md` defines the current actionable work and its status.
- `CHANGELOG.md` records implemented changes and project history.

This document follows the project's progressive planning strategy.

Only the active phase should contain a detailed implementation task breakdown. Future phases remain unplanned until they are ready to begin.

## 2. Task Management Principles

All tasks must follow these principles:

- Tasks must be concrete, actionable and independently verifiable whenever possible.
- Each task must have a clear objective and completion criteria.
- Dependencies must be identified before implementation.
- Validation must be appropriate to the task's risk and impact.
- Completed tasks must have supporting validation evidence where applicable.
- Tasks must not be marked complete merely because implementation has finished.
- Existing project specifications and architectural decisions must be respected.
- Unplanned scope expansion must be avoided.
- The task list must reflect the actual repository state.

## 3. Task Status

Use the following statuses consistently.

| Status | Meaning |
|---|---|
| `PENDING` | Not started. |
| `IN_PROGRESS` | Currently being implemented. |
| `BLOCKED` | Cannot proceed because of an unresolved dependency or issue. |
| `VALIDATION` | Implementation is complete and undergoing validation. |
| `COMPLETED` | Acceptance criteria have been satisfied and required validation has passed. |
| `CANCELLED` | Explicitly removed from the project scope. |

A task must not be marked `COMPLETED` while required validation remains outstanding.

## 4. Priority Levels

| Priority | Meaning |
|---|---|
| `CRITICAL` | Required to protect project integrity, security or essential functionality. |
| `HIGH` | Required for the active milestone or a major dependency. |
| `MEDIUM` | Important but does not immediately block progression. |
| `LOW` | Useful improvement that can be deferred. |

Priority must reflect actual project impact, not implementation convenience.

## 5. Task Format

Every actionable task should use this structure:

```markdown
## P0-001 — Task title

- **Status:** PENDING
- **Priority:** HIGH
- **Dependencies:** None

**Description:**

What must be accomplished.

**Acceptance criteria:**

- [ ] Verifiable requirement.

**Validation:**

- Required checks.

**Evidence:** Validation report or relevant artifact, when applicable.

**Notes:** Relevant implementation decisions or limitations (optional).
```

The heading carries the task ID.

Use stable task IDs. Do not reuse IDs after a task has been cancelled or removed.

## 6. Overall Phase Status

The following table provides a high-level overview of project progression.

| Phase | Name | Planning status | Progress |
|---|---|---|---|
| P0 | Project Foundation | COMPLETED | 100% (7 of 7 tasks) |
| P1 | Core Architecture | COMPLETED | 100% (8 of 8 tasks) |
| P2 | Shell Foundation | COMPLETED | 100% (9 of 9 tasks) |
| P3 | System Integrations | COMPLETED | 100% (12 of 12 tasks) |
| P4 | Core User Experience | COMPLETED | 100% (29 of 29 tasks) |
| P5 | Visual Refinement | NOT PLANNED | — |
| P6 | mao Assistant | NOT PLANNED | — |
| P7 | Reliability and Optimization | NOT PLANNED | — |
| P8 | Installation and Release | NOT PLANNED | — |

Progress percentages must reflect completed tasks in the relevant phase, not estimated effort or elapsed time.

A phase must not be treated as complete until its milestone requirements in `ROADMAP.md` have been satisfied.

---

# 7–10. Completed Phases — P0 to P3

P0 Project Foundation, P1 Core Architecture, P2 Shell Foundation and P3 System Integrations are COMPLETED. Their tasks, acceptance criteria and evidence are in `TASKS_ARCHIVE.md` (§7 to §10, unchanged). Completed phases are moved there when the next phase starts.

---

# 11. Active Phase — P4: Core User Experience

**Objective:** The main user-facing functionality of mao-shell, on the services of Phase 3 (`ROADMAP.md` Phase 4).

**Phase status:** COMPLETED (2026-12-06; planned 2026-12-02). Evidence in P4-023. Released as `v0.4.0`. Phase 5 is not planned yet.

**Phase numbering:** on 2026-12-02 the mao Assistant phase was inserted as Phase 6. Completed tasks written before that date call Reliability "Phase 6" and Installation "Phase 7"; they are now Phases 7 and 8.

**Planning inputs** (inspected 2026-12-02, read-only):

- **Present:** `awww` 0.12.1, `waypaper`, `rofi`, `flameshot`, `cliphist`, `grim`, `qalc`, `pavucontrol`, `nm-connection-editor`, `kitty`, `dolphin`, ImageMagick.
- **Missing:** `fd`, `ddcutil`, `brightnessctl`, `powerprofilesctl`, `blueman-manager`, `qt6-imageformats`. No Wi-Fi hardware and no battery.
- **Quickshell 0.3.2 provides** (type information): `DesktopEntries`, `SystemTray`, DBus menus, networking `connectWithPsk` and `scannerEnabled`, Bluetooth `pair`. No Bluetooth agent was found.
- **Wallpaper:** 1,891 images in `~/wallpaper-downloader/pics`. The existing script (`~/.config/hypr/scripts/main_select_walpapper.sh`, `SUPER + D`):
  - is interactive (rofi) and takes no image argument;
  - sets only the focused monitor;
  - uses `sudo` for the rEFInd and SDDM themes, and runs `wallust_colors.sh`, which restarts Waybar.
- **Binds in use** that conflict with §29.3: `SUPER + C` (close window). `SUPER + Space`, `A`, `W`, `X` and `SUPER + SHIFT + E` are not in `keybindings.lua`. The final binds are proposed in `docs/HYPRLAND_INTEGRATION.md`, not applied.

**Principles for this phase:**
- Modules use services only, never commands or daemons directly.
- All work runs in the nested Hyprland, with fakes and private buses. Waybar, rofi, dunst and the user's configuration are untouched.
- Each surface ships with keyboard use, focus, missing-dependency and error states.
- Visual refinement is Phase 5.

**Out of scope:**
- The production switch (an authorized step, still pending).
- Assigned to later phases on 2026-12-02 (user decision): audio visualizer (§12), lock screen (§30), automations (§28), custom launcher actions (§19.9) and usage statistics (§33) in Phase 5; mao Assistant (§27) in Phase 6; diagnostics (§32) and disk cleanup (§42) in Phase 7.

**Pending decisions:**
- ~~Icon source (P4-002).~~ Resolved 2026-12-02: a small SVG set of our own in `assets/icons/`, coloured by the theme.
- ~~Wallpaper apply mechanism (P4-018).~~ Resolved 2026-12-02: mao-shell runs `awww` for all monitors and then the Wallust script; rEFInd and SDDM are not updated for now. The user's script is not modified. `wallust_colors.sh` reads the wallpaper path from `~/.config/hypr/scripts/.current_wallpaper_path` and restarts Waybar, so the exact steps are shown for authorization before they first run on the real session.
- **rEFInd and SDDM backgrounds** (requested 2026-12-02): a settings section to edit them. It needs root for system files, so it is designed and authorized separately and is not part of P4-018 or P4-019 yet.
- **Command mode** (P4-006): decided 2026-12-02 that almost everything that is no danger to the system is allowed. It is read as a broad allow-list (§19.5), without a shell, privilege escalation or destructive commands. The concrete list is shown to the user before implementation.
- ~~Geolocation and weather providers (P4-015).~~ Resolved 2026-12-02: ip-api.com for geolocation (about 45 requests per minute, non-commercial; its free endpoint is plain HTTP, to be verified and stated in the settings). Weather uses a free provider, Open-Meteo by default (§16.3), and the user can switch to another provider. The refresh interval is recorded in P4-015. Changed 2026-12-04 to ipwho.is over HTTPS (P4-015).
- ~~Placement of the unassigned sections.~~ Resolved 2026-12-02 (see Out of scope; clipboard and files are P4-024 and P4-025).
- ~~Settings surface and scope (P4-019).~~ Resolved 2026-12-04 (user decision): a normal Hyprland window (`FloatingWindow`), not a panel; the work is split. P4-019 is the window, navigation, search, IPC and the simple sections; notifications (P4-026), icons (P4-027), bars and widgets (P4-028) and shortcuts (P4-029) follow as separate tasks.

**Design notes for Phase 5:** visual changes the user leaves for later (user decision, 2026-12-06). They do not block Phase 4 tasks. Each section gets a design pass in Phase 5, before `v1.0.0` (`ROADMAP.md` Phase 5). Notes are added here as the user gives them.
- Wallpaper selector (P4-018): some visual changes the user will describe ("algo más loco").

**Task order:** (P4-001, P4-002) → P4-003 → P4-004 → P4-007 → (P4-008 to P4-015 in any order) → P4-016 → P4-017 → P4-019 → (P4-026 to P4-029) → (P4-005, P4-006, P4-018, P4-020, P4-022, P4-024, P4-025) → P4-021 → P4-023.

## P4-001 — Translations

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P3-011

**Description:**

User-visible text separate from QML, before Phase 4 adds most of it (`COMPONENT_SPECS.md` §34.9).

**Acceptance criteria:**

- [x] JSON files for Spanish and English in `translations/`, loaded through the configuration service.
- [x] The language follows the system, falls back to Spanish, and can be set and persisted in the configuration; changes apply live.
- [x] Missing keys fall back predictably and are logged once; parsing and lookup are unit tested.
- [x] Existing user-visible text uses it, and dates and numbers are locale-aware.

**Validation:**

- Unit tests; headless integration test of detection, override, missing key and invalid file.

**Evidence:**

- `services/config/TranslationService.qml` and `translationLogic.js`, `translations/es.json` and `en.json`, setting `language`; documented in `DESIGN_PATTERNS.md` §5. The workspaces, window title and clock widgets use it.
- `tests/services/config/tst_translationLogic.qml`: 6 tests.
- `tests/integration/translation-service.sh`: all 34 checks passed (2026-12-02). They cover:
  - both languages having the same keys and placeholders, and every key used in the code existing;
  - `es_ES`, `en_GB`, `fr_FR` and `C` system languages, with their dates;
  - live override, persistence and an unsupported language;
  - missing keys logged once, non-text entries, and invalid, repaired and missing files.
- Nested run with a screenshot: the clock panel shows "2 de diciembre de 2026".
- `scripts/check.sh --runtime`: 40 passed, 0 failed.
- Not covered: plural forms, which come with the first text that needs them.

## P4-002 — Icons and Control Primitives

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P3-011

**Description:**

The icon style (§8.7) and the shared controls the next tasks need (`DESIGN_PATTERNS.md` §2).

**Acceptance criteria:**

- [x] Our own SVG set in `assets/icons/`, under the project licence, coloured by theme tokens.
- [x] An icon component with accessible labels and theme colours; state is not shown by colour alone.
- [x] Toggle, slider, circular dial, text field and scrollable list, with keyboard use, visible focus, disabled state and reduced motion.
- [x] The user can replace icons and always return to the base ones (added 2026-12-02).
- [x] Requested values and reported state stay separate, so a control never claims an unconfirmed change.

**Validation:**

- Unit tests of the logic; `ComponentPreview` screenshots; keyboard check in the nested session.

**Evidence:**

- `assets/icons/`, `Icon`, `Toggle`, `Slider`, `Dial` (on `RangeInput`), `TextField` and `ScrollList`; documented in `DESIGN_PATTERNS.md` §2. Preview: `tests/visual/ControlsPreview.qml`.
- Unit tests: `tst_rangeLogic.qml` (6) and `tst_iconLogic.qml` (2, including that every icon name loads).
- Nested run, screenshots reviewed (2026-12-02): every icon and tone, and each control normal, disabled, busy and with an error. Not saved to the evidence directory.
- Keyboard in the nested session (`hl.dsp.send_shortcut`): Space on the toggle; Right, Home and Page Up on the slider; End and the focus ring on the dial; typing and Return in the field; Down, Page Down, Return, End and Up in the list; Tab order, skipping a disabled toggle. The values read over IPC matched.
- A toggle confirmed one second later followed its reported state.
- The user checked the pointer in the nested session and approved the style (2026-12-02).
- Icon replacement and return to the base icons, added at the user's request: `IconService`. `tests/integration/icon-service.sh`: 33 checks passed. `tst_iconOverrideLogic.qml`: 3 tests. Screenshot: a black and a blue replacement take the theme colours. The settings page for it is part of P4-019.
- `scripts/check.sh --runtime`: 42 passed, 0 failed.

## P4-003 — Overlays, Lateral Panels and Subpanels

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-002

**Description:**

Shared surfaces for the launcher, dashboards and dialogs (§7, §21.2–21.3), extending `PanelService`.

**Acceptance criteria:**

- [x] Full-screen overlay host with scrim, on the focused monitor, created only while open.
- [x] Lateral panel with fixed navigation sidebar and stable dimensions; at most two subpanels, the oldest closing when a third opens, with back navigation.
- [x] Confirmation dialog for destructive actions; its default focus is never the destructive choice.
- [x] Escape, click outside and focus return behave the same everywhere; one main surface is open at a time.
- [x] Closes cleanly when its monitor is removed.

**Validation:**

- Unit tests of the panel logic; headless IPC test; nested run with hotplug and screenshots; manual pointer check by the user.

**Evidence:**

- Unit tests: `tst_panelLogic.qml` (subpanels, views, monitor removal, dialog defaults) and `tst_lateralLogic.qml`. Headless: `tests/integration/panels.sh` with `tests/visual/SurfacesPreview.qml`.
- Nested run with a private bus (58 s, PASS, no warnings):
  - the surface windows exist only while open (`hyprctl layers`), and an overlay without a monitor opens on the focused one;
  - Escape closes one level at a time, and focus returns to the window;
  - Return on the destructive dialog answers `false`, and Tab then Return answers `true`;
  - a panel with a pending dialog on a virtual output closes and cancels it when the output is removed;
  - opening one surface closes the other.
- Screenshots of overlay, lateral panel, subpanels, dialogs and hotplug reviewed (kept in the session scratchpad only).
- Pointer check by the user (2026-12-02): everything worked as described.
- Added at the user's request: Escape closes the subpanel under the pointer, and a click on an empty part of the main panel closes the subpanels. The same item structure passed a throwaway QtTest with simulated pointer and Escape (hover also over buttons). In the nested run, Escape closed the newest subpanel when the pointer was on none. `hyprctl` cursor moves send no pointer events there, so the real panel was left to the user's check.
- Pointer check of those two changes by the user (2026-12-02): correct.

## P4-004 — Launcher: Applications

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-001, P4-003

**Description:**

Launcher window and application search (§19.1–19.2).

**Acceptance criteria:**

- [x] Opens by IPC and global shortcut with the search field focused and applications shown at once.
- [x] Applications come from `DesktopEntries`; the list filters live and is ordered by locally persisted usage counts.
- [x] Icon, name and description; empty state; keyboard use; launching closes the launcher.
- [x] Terminal applications use the detected terminal; arguments are never joined into a shell string.

**Validation:**

- Unit tests of matching and ordering; integration test with temporary desktop entries; nested run; opening time measured.

**Evidence:**

- Unit tests: `tst_applicationLogic.qml` (search, order, usage file, terminals, commands) and `tst_launcherLogic.qml`.
- `tests/integration/application-service.sh` with temporary desktop entries only: hostile arguments stay apart, terminal, working directory, usage order and persistence, disabled collection, entries added and removed, missing terminal, broken usage file.
- Nested run (private bus): global shortcut, 54 applications, filtering, empty state, arrows and Page Down, Escape, and Enter launching kitty in the nested session and closing the launcher.
- Opening time, request to first frame with the list: 67 ms the first time, 42, 44, 49 and 61 ms afterwards.
- Reopening a focused text field makes Qt log a text-input warning (`enableSurface`); typing works, and it was added to the known noise.
- Limitation: a detached launch cannot report that the program failed afterwards.
- Pointer and look check by the user (2026-12-02): correct.
- The user saw windows covering each other in the nested session. It also happens there without mao-shell: the nested config did not suppress maximize requests, unlike the user's. The rule was added to `run-nested.sh`.

## P4-005 — Launcher: Calculator and File Search

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-004

**Description:**

Prefix modes `c` and `f` (§19.3–19.4).

**Acceptance criteria:**

- [x] The calculator handles arithmetic, parentheses, percentages and powers with its own parser (no `eval`); errors do not close the launcher and results are not copied.
- [x] File search covers the home directory with hidden files, substring and fuzzy matching, bounded results and cancellation of stale searches, through `CommandRunner`.
- [x] Files open with their default application; file names are data, never shell text, and are not logged.

**Validation:**

- Unit tests with hostile names and expressions; integration test on a temporary home; search cost measured.

**Evidence:**

- [x] `modules/launcher/calculatorLogic.js` (parser, `format`, mode `c `) and the calculator view in `LauncherView.qml`; `services/files/FileService.qml` and `fileSearchLogic.js` (mode `f `), new directory `services/files/` (DESIGN_PATTERNS §20). IPC `launcher open <text>`.
- Unit tests: `tst_calculatorLogic.qml` (9: arithmetic, powers, percentages, errors, hostile input such as `alert(1)`, `$(reboot)`, 300 characters and 100 nested levels), `tst_fileSearchLogic.qml` (8: glob and shell text in queries, NUL output with newlines in names, ranking).
- Integration: `file-service.sh` on a temporary home with hostile names (`$(touch PWNED).txt`, `-rf`, `star*[x].md`, a newline): substring, fuzzy, path and hidden matches, the result limit, only the latest of three quick queries answered, `xdg-open` (fake) given one absolute path, a non-result refused, nothing executed and no names in the log. `check.sh`: 57 passed.
- Search cost on the real home (660,000 entries, read only, headless, names not printed): first results about 100 ms, complete 0.3–2.4 s depending on the query; a full `find` pass is about 1.3–1.6 s, so the first pass is limited to four folder levels.
- Nested run (over IPC `launcher open`): "f hyprland" gave 27 results; switching to the calculator and closing the launcher cancelled the search. The first run found that the view read a not yet updated binding when the text changed (fixed: the query is read from the text). Screenshots could not be taken: the nested window was behind another window.
- User check (2026-12-05): everything tested works very well.

## P4-006 — Launcher: Global Search, Quick Actions and Command Mode

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-004, P4-007

**Description:**

Settings, modules, devices and actions in search, and the allow-listed command mode (§19.5–19.8).

**Decisions (user, 2026-12-05):** the command allow-list is system information (`uptime`, `date`, `cal`, `df`, `free`, `lsblk`, `uname`, `whoami`, `sensors`, `nvidia-smi`, `fastfetch`) and network information (`ip` read only, `ping` with at most 5 packets); packages and desktop commands are left out. Commands get no input and stop after 15 s; interactive programs are refused.

**Acceptance criteria:**

- [x] The allow-list is agreed with the user before implementation; anything else is rejected with an explanation.
- [x] Commands run without a shell, with stdout, stderr, exit code, timeout, cancellation and per-session history.
- [x] Quick actions go through services; destructive ones use the confirmation dialog.
- [x] No web results.

**Validation:**

- Unit tests of the allow-list and argument handling; integration test with fake commands.

**Evidence:**

- [x] `services/applications/CommandModeService.qml` and `commandModeLogic.js` (allow-list, word splitting, per-command option rules, `ip` read only, `ping` count), `modules/launcher/CommandView.qml`; `modules/launcher/launcherActions.js` and the actions in `LauncherView.qml`. Settings in search were already done in P4-019; files stay behind the `f ` prefix (P4-005), so a plain search never walks the home folder.
- Unit tests: `tst_commandModeLogic.qml` (9: allowed lines, refused options such as `date -s`, `nvidia-smi -pm`, `ip addr add`, `ping -f`, chained or quoted shell text), `tst_launcherActions.qml` (4).
- Integration: `command-mode.sh` with fake commands: arguments arrive as typed and `$HOME` is not expanded, stdout, stderr and exit code kept, escape sequences removed, `-c 4` added to ping, refused and missing commands explained and never run, one command at a time, cancel, `help` and `clear`. `check.sh`: 59 passed.
- Nested run: `uname -sr`, `df -h /` and `ping -c 1 127.0.0.1` ran (exit 0), `rm -rf ~` was refused; no QML errors. Screenshots could not be taken (the nested window was behind another window).
- Not verified on screen: running a quick action with Enter (same service calls as the dashboard and Control Center).
- User check (2026-12-05): everything works as described.

## P4-007 — Power Menu

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-003

**Description:**

Suspend, reboot, shutdown and log out (§18).

**Acceptance criteria:**

- [x] A session service owns the actions, through logind and Hyprland, and reports failures.
- [x] Reboot and shutdown need confirmation; suspend and log out follow §18; hover never acts.
- [x] The lock screen action is hidden until a lock screen integration exists.

**Validation:**

- Integration test against fakes only: the user's session is never suspended, ended or rebooted by a test.

**Evidence:**

- Log out asks for confirmation (user decision, 2026-12-02; §18 updated).
- Unit tests: `tst_sessionLogic.qml`. `tests/integration/session-service.sh` with a fake logind on a private system bus: availability, confirmation and cancelling, the three calls, failures (inhibited, denied, other), dry run, no logind.
- Nested run with the dry run checked first: shortcut, arrows, Return on the focused Cancel, Tab and Return to accept (logged, not executed), suspend direct. Screenshots reviewed.
- Not run: the real actions and the real Hyprland exit, by design. No test exercises the log out dispatch.
- User check (2026-12-02): correct, except that the arrows sometimes jumped very fast between the first and last option. Not reproduced: simulated presses moved one step each. Arrows now move one step per press, ignore key repeat and wrap around (user request).
- The user then found that it happens after using the pointer. With an emulated pointer and keyboard (nested compositor only), hover and keyboard focus were two separate highlights, and a held key repeated about 25 times per second; the fast jumping itself was not reproduced. Pointer and arrows now share one selection, key repeat is ignored, and arrow events and keyboard focus changes are logged at debug level.
- Second user check (2026-12-02): it still happens occasionally; the user suspects the nested debug session. The log of that run (17:09) shows no run of unexpected steps: presses 170 ms or more apart, each from where the last left off or where the pointer could have moved it, repeats ignored, and the window kept the keyboard focus. So the selection did not jump, and the flicker is most likely stale frames of the nested compositor (not proven).
- To recheck in the real session at the production switch (P4-023 review).

## P4-008 — Performance Indicators and Dashboard

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-001, P4-002

**Description:**

CPU, RAM and GPU in the bar and the performance dashboard (§10).

**Acceptance criteria:**

- [x] Bar widgets acquire metrics only while visible.
- [x] Per-core use and fan sensors are added to the service when available; unavailable metrics are hidden.
- [x] Hover opens the contextual dashboard, which never changes state.

**Validation:**

- Unit tests with captured samples; nested screenshots; polling cost measured.

**Evidence:**

- Unit tests: `tst_metricsLogic.qml` (cores, fans, GPU fan) and `tst_performanceLogic.qml`.
- Nested run (private bus, emulated pointer): hover opens the dashboard and leaving closes it; 12 cores, CPU, GPU and NVMe temperatures; screenshot reviewed. Polling stops when the bar is retracted or hidden and resumes when it is revealed.
- Cost of the shell process and its finished children: 22 ticks in 20 s with the bar visible (about 1.1 % of one core), 23 in 10 s with the dashboard open (2.3 %), 0 in 10 s retracted.
- This machine has no hwmon fans, so fan RPM is covered by unit tests only.
- User check (2026-12-02): works well; the bar icons were too small. They are now 22 px instead of 15 and use the text colour, with the value next to the icon and in normal text size (new icon size `md`). Screenshot reviewed.

## P4-009 — Audio and Media Controls

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-001, P4-002

**Description:**

Bar widgets and dashboards for audio and media (§11, §13).

**Acceptance criteria:**

- [x] Speaker and microphone indicators; click toggles mute; dashboard with volume dial and device selection.
- [x] Media widget with title, artist, cover and state; dashboard with controls and player selection, honouring capabilities.
- [x] Covers load asynchronously at bounded size; missing covers have a fallback.
- [x] State follows external changes live.

**Validation:**

- Nested or headless runs with the private PipeWire and fake players; real audio and players only with the user's agreement.

**Evidence:**

- Unit tests: `tst_audioWidgetLogic.qml`, `tst_mediaWidgetLogic.qml` and `tst_mediaLogic.qml` (selection, raise). `media-service.sh`: raise and player selection.
- `run-nested.sh --fake-media`: private PipeWire and two fake players; the user's volume was unchanged after the run.
- Nested runs with an emulated pointer: hover opens each dashboard without changing state; a click on the speaker, microphone or play/pause acts and does not pin; a click on the percentage or the track pins; a dial drag outside the panel keeps it open until release; changes made with `wpctl` and by the players are shown live; a 1200x1200 cover and a missing one (fallback); long title elided; vertical bar. Screenshots reviewed.
- Fixed on the way: the audio widget stayed hidden when audio arrived after it was created.
- User feedback (2026-12-02): likes it and asked for the playback time. Added to the media dashboard (bar, elapsed and total; unknown lengths show only the elapsed time), with unit tests, `media-service.sh` (seek and advance) and a reviewed screenshot. Several panels at once is in the backlog (`ROADMAP.md` §11).
- User feedback (2026-12-02): asked to seek too. The bar is a slider when the player allows it and sends one request on release.
- User check (2026-12-02): approved ("todo bien"), playback time and seeking included.
- Not recorded: http(s) covers and real players were not tested by the agent.

## P4-010 — Network Controls

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-001, P4-002

**Description:**

Network indicator, dashboard and Wi-Fi and VPN controls (§14).

**Acceptance criteria:**

- [x] Indicator and dashboard with type, name, address and traffic; traffic is read only while shown.
- [x] Wi-Fi list, switch, connect, disconnect and forget through `Quickshell.Networking`; passwords are never logged, persisted or passed on a command line.
- [x] VPN state; controls only where a safe interface is verified.
- [x] Failures are reported; Wi-Fi controls are hidden without Wi-Fi hardware.

**Validation:**

- Extended fake NetworkManager; the user's connection is never toggled. Real Wi-Fi cannot be tested here.

**Evidence:**

- Unit tests: `tst_networkLogic.qml` (VPN, traffic, security, sorting, password, request outcome) and `tst_networkWidgetLogic.qml`.
- `network-service.sh` on the extended fake NetworkManager: list, wrong and right password, saved and open networks, disconnect, forget, switch, a refused request, scanning and traffic only while consumed. Names and passwords are not in the log, and the user's NetworkManager state is unchanged.
- `run-nested.sh --fake-network`, with an emulated pointer and keyboard: hover, list, wrong password (reported) and right one (connected), Wi-Fi off, cable unplugged. Screenshots reviewed.
- Passwords: sent only to NetworkManager over D-Bus (it stores them, as with any other client). IPC cannot give one. The field is cleared when it is sent.
- VPN: state only. No control interface could be verified here (Tailscale needs operator rights, and there are no NetworkManager VPN profiles), so there are no VPN controls.
- Not tested: real Wi-Fi (no hardware). Enterprise and WEP networks are shown as not supported.
- User check (2026-12-02): all works; asked for names of their own for the connections. Added as aliases in the settings (`network.aliases`), with unit tests and a nested run. At their request the name itself is the control (hover, click or Enter), without a pencil.

## P4-011 — Bluetooth Controls

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-001, P4-002

**Description:**

Indicator, dashboard, device management and pairing (§15).

**Acceptance criteria:**

- [x] Devices by category with state and battery; the indicator never toggles Bluetooth.
- [x] Power, connect, disconnect, remove and discovery, with a failed connect reported (P3-008 note).
- [x] Pairing: Quickshell 0.3.2 exposes `pair` but no agent in its type information, so the agent workflow is investigated first and its limits are shown to the user.
- [x] Discovery stops when the view closes.

**Validation:**

- Extended fake BlueZ; real devices only with the user's agreement.

**Evidence:**

- Agent investigation: neither the qmltypes nor the binary of Quickshell 0.3.2 has a BlueZ agent. `bluetoothctl --agent` on a pipe (5.88, already installed) answers all the questions of §15.5. Limits are in `DESIGN_PATTERNS.md` (Bluetooth).
- `bluetooth-service.sh` on the extended fake BlueZ: discovery only while consumed, every kind of question with right and wrong answers, cancel, power off during a pairing, failed connect, remove. Codes, names and addresses are not in the log, bluetoothctl leaves no history, and the user's adapter is unchanged.
- Unit tests: `tst_bluetoothLogic.qml`, `tst_pairingLogic.qml`, `tst_bluetoothWidgetLogic.qml`.
- `run-nested.sh --fake-bluetooth` with an emulated pointer and keyboard: hover, list, search, wrong and right PIN, code to type, failed connect, remove, power off. Closing the panel during a pairing left discovery on; fixed and rechecked. Screenshots reviewed.
- Real headset with the user's agreement (Nothing Ear, 2026-12-03): found, number comparison asked and accepted, paired, bonded and trusted. It then had no audio and dropped, because pairing opens only the link, which already counts as connected, and the profile connection was skipped. A manual connect gave the audio output and battery (80 %). Fixed: the agent always connects after pairing; covered on the fake. Removed and paired again with the fix: connected with audio and battery by itself, and no address in the service log lines.
- Not tested: several adapters, other real devices.
- User check with the real headset (2026-12-03): the panel is approved.

## P4-012 — Update Indicator

- **Status:** COMPLETED
- **Priority:** LOW
- **Dependencies:** P4-001, P4-002

**Description:**

Update widget (§17.2–17.4).

**Acceptance criteria:**

- [x] Icon always shown, with count and the three states distinguishable without colour.
- [x] Hover shows details; age is shown only when reliable.
- [x] Click opens the detected terminal for a manual update; nothing is installed automatically.

**Validation:**

- Fake tools; nested screenshots of every state.

**Evidence:**

- Each state has its own icon: up to date, pending, failed (with the last valid count). Unknown and unavailable use the neutral icon in the muted tone and a text. The age comes only from yay, and only while its last check is valid; official packages have none.
- A click on the indicator opens the terminal; hovering opens the details, which also have the button.
- `update-service.sh` (fake tools, closed `PATH`): yay, pacman without it, a missing terminal, and a check by itself after pacman's log changes. Unit tests: `tst_updatesWidgetLogic.qml`.
- `run-nested.sh --fake-updates`: screenshots of pending, failed and up to date; a click opened kitty with the (fake) update. The real tools were never run.
- Not tested: a real update from the indicator; other terminals.
- User check (2026-12-03): it was at the end of the top bar; moved to its start, first, as §9.1 says. Bluetooth now comes before the network, also as §9.1. The real tools give 208 official and 6 AUR updates; the user's Waybar counts AUR only. The user chose the total for the bar; the panel was checked with the real count (208 + 6 = 214).
- User check (2026-12-03): approved. The media player moved to the center of the bottom bar at their request (§9.2); the visualizer stays in Phase 5.

## P4-013 — Notifications UI and Do Not Disturb

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-001, P4-003

**Description:**

Notification cards, indicator, history panel and DND (§22, §31.2).

**Acceptance criteria:**

- [x] Cards from the bottom of the right bar, grouped by application, expandable, with actions; hover pauses expiry.
- [x] Indicator with unread count; panel with grouped history.
- [x] History kept seven days, with private file permissions; bodies are never logged.
- [x] DND: manual, temporary and scheduled, with exceptions, persisted.
- [x] Text and images from applications are treated as untrusted.

**Validation:**

- Private bus only: grouping, expiry pause, actions, restart persistence and DND. The real name is not claimed.

**Evidence:**

- Decisions (user, 2026-12-03): urgency from the application; one card per application with "+N", expanded by a click, three at most, on the focused monitor; Do Not Disturb lets critical ones and excepted applications through, for 30 min, 1 h, 2 h, until tomorrow or daily; history on disk with texts.
- `notification-service.sh` on a private bus: persistence and mode 600, seven days, transient left out, untrusted content, expiry pause, Do Not Disturb (manual, temporary, kept after a restart, scheduled and skipped, exceptions, critical). The user's daemon is unchanged.
- Unit tests: `tst_notificationLogic.qml`, `tst_dndLogic.qml`.
- Nested run: screenshots of cards, critical card, actions and panel; an emulated pointer over the cards pauses expiry and leaving resumes it.
- Not verified on screen: an expanded card and the bell in Do Not Disturb. Not covered here: notification sound (§31.1) and turning Do Not Disturb on from the dashboard (P4-016) and the Launcher; schedule times and card settings are edited in P4-019.
- The frame is below fullscreen windows, so cards are not seen over them.
- User check (2026-12-04): looks good; asked how errors and critical ones are told apart. Added kind, importance and rules by application (§22.4), with unit and integration tests. Their editor is part of P4-019.
- User check (2026-12-04): approved.

## P4-014 — System Tray

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-002

**Description:**

Tray widget (§23).

**Acceptance criteria:**

- [ ] Items with icons, states and menus through `Quickshell.Services.SystemTray`; configurable visibility and bar.
- [ ] Behaviour with the existing watcher (`kded6` owned it at the Phase 3 inspection) is verified before implementation; mao-shell does not compete with it.

**Validation:**

- Private bus with a fake item; read-only run on the real session with the user's agreement.

**Evidence:**

- Inspection (2026-12-04): nobody owns `org.kde.StatusNotifierWatcher` on the user's bus now (`kded6` is only activatable) and Waybar has no tray. Quickshell 0.3.2 registers its own watcher only when the name is free and otherwise joins the existing one as a host. So `TrayService` starts on a private bus, or elsewhere only as a host of an existing watcher; without one the status is `noWatcher`. Becoming the real session's watcher is left to the production switch.
- [x] Items with icons (by name and from pixels), states (passive, active, needs attention), tooltips and menus (check marks, separators, submenus, disabled entries, layout changes); right bar by default, placeable on any bar like every widget; `tray.hidden` and `tray.showPassive`, with a chevron for the rest and a hide/show row in each menu.
- [x] Does not compete: `tray-service.sh` checks `noWatcher` without claiming the name, joining a watcher owned by another program without taking it, and that the user's watcher is untouched.
- `tray-service.sh` on a private bus with `fake_tray_item.py`: items, repeated ids, live changes, activate, secondary activate, scroll, menus and triggers, hidden and passive items saved in the configuration, titles not logged.
- Unit tests: `tst_trayLogic.qml`.
- Nested run `run-nested.sh --check 8 --temp-config --fake-tray --screenshot`: passed; both fake icons shown on the right bar; the watcher and host names only on the private bus.
- User check (2026-12-04, `run-nested.sh --temp-config --fake-tray`): the functions work; the fake items' icons are only test icons (real applications bring their own).
- Read-only run on the real session (2026-12-04, user agreed): headless, temporary XDG directories, no PipeWire or system bus, stopped after 3 s. Status `noWatcher`, no items; on the user's bus the shell had only its unique connection, and `org.kde.StatusNotifierWatcher` stayed unowned before and after.

## P4-015 — Calendar and Weather

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-001, P4-002

**Description:**

Clock dashboard with calendar, and the weather service (§16).

**Acceptance criteria:**

- [ ] Open-Meteo by default behind a replaceable service, with a provider setting; IP geolocation (ipwho.is over HTTPS since 2026-12-04); refresh interval recorded before implementation.
- [ ] IP geolocation can be disabled; the location is cached and never logged; manual city or coordinates are supported.
- [ ] Cached results with loading, error, offline and stale states; no request per opening.

**Validation:**

- Unit tests; integration test against a local fake server; one real request with the user's agreement.

**Evidence:**

- Decisions (user, 2026-12-04): refresh every 30 minutes, data marked stale after 1 hour without a successful update; IP geolocation through ipwho.is over HTTPS (no key, 1,000 requests per day, commercial use allowed) instead of ip-api.com, whose free endpoint is plain HTTP only; clock panel with clock, date and month calendar on the left and the weather card (current, hourly strip, five days) on the right.
- [x] Open-Meteo behind `PROVIDERS` in `weatherLogic.js` with `weather.provider` (an unknown provider is reported as an error); geolocation through ipwho.is; refresh 30 min recorded above.
- [x] `weather.autoLocate` can be turned off; `weather.city` (Open-Meteo geocoding) and `weather.coordinates`; the location is cached (mode 600), rounded to two decimals, never logged and not given by IPC.
- [x] Cache with loading, ready, error, offline, noLocation and stale states; the last data stays on failure; opening the panel asks for nothing and a restart reuses the cache.
- `weather-service.sh` against `fake_weather_server.py` on 127.0.0.1: IP location and forecast parsing, private cache, no request on restart, manual refresh reusing the IP location, error and offline keeping the data, stale data, refused geolocation falling back to the city, coordinates without lookup, noLocation, unknown city, live units, provider and enabled, place and coordinates not logged.
- Safety: the integration harness and `run-nested.sh` send weather requests to a closed local port unless `--fake-weather` or `--real-weather` is given; no real request has been made.
- Unit tests: `tst_weatherLogic.qml`; calendar grid, months and age in `tst_clockLogic.qml`.
- Ten weather icons added to `assets/icons/`.
- Nested runs with `--fake-weather`: passed; screenshot of the clock panel (clock, date, calendar starting on Monday with today marked, weather card with hours and five days) reviewed.
- Incident (2026-12-04 09:15): the `--fake-tray` nested session still open from P4-014 hot-reloaded the new code. It had been started before the closed-port default existed, so it made one real round of requests (ipwho.is and Open-Meteo) before the user's agreement and wrote `~/.cache/mao-shell/weather.json` (mode 600; the place was not logged). Found and reported to the user, session stopped. Sessions started since then carry the closed-port default. `run-nested.sh` now deletes the weather cache of `--fake-weather` and `--real-weather` runs whatever the outcome; before, an interrupted interactive run left it in the log directory (leftovers removed).
- Real request: the user ran `run-nested.sh --temp-config --real-weather` (09:41): location from IP and forecast received, status ready, no errors.
- User check (2026-12-04): looks very good. At the user's request the cache written by the incident was deleted.
- Follow-up at the user's request (2026-12-04): more details from the same request (humidity, wind and gusts, pressure, UV with level, visibility, clouds, rain today, sunrise, sunset), added to §16.5, in a 3×3 grid under the current conditions; six new icons. Unit and integration tests extended; nested screenshot reviewed (four columns cut the text, so three). User check with `--fake-weather` and `--real-weather`: looks good. A killed interactive run (Claude Code interrupts with SIGKILL) still left its weather cache; `run-nested.sh` now removes the caches of runs whose nested Hyprland is gone at startup, and runs without a weather option treat the closed-port failures as known noise. `check.sh --runtime`: 50 passed.

## P4-016 — General Dashboard

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-003, P4-008, P4-010, P4-011, P4-015

**Description:**

General Dashboard (§21.1–21.4).

**Acceptance criteria:**

- [x] Opened from the right bar button, IPC and shortcut.
- [x] Clock, calendar, weather, performance, network, devices, workspaces and active window, from existing services.
- [x] Quick actions; unsupported ones are hidden.

**Validation:**

- Nested run on two outputs; screenshots; idle cost after closing.

**Evidence:**

- [x] Right bar button (`dashboard` widget, start of the right bar), IPC (`panels open dashboard <screen>`) and the global shortcut `mao-shell:dashboard` (F3 in the nested config). The user's bind is only proposed (`SUPER + ALT + D`, unbound; `SUPER + D` runs the user's wallpaper script) in `docs/HYPRLAND_INTEGRATION.md`.
- [x] Clock, date, calendar, weather, performance, network, connected devices (audio output and Bluetooth), workspaces and active window, all from existing services; a click on weather, performance, network or devices opens the existing dashboard as a subpanel (subpanel width 340 → 412 so they fit).
- [x] Quick actions: Do Not Disturb, only while mao-shell serves notifications; lock screen (Phase 5), screenshot (P4-022) and settings (P4-019) are hidden until they exist.
- Nested runs: main view, two subpanels and quick action reviewed in screenshots; a second output (`MAO-TEST-2`) gets the panel with its own workspaces, and removing it closes the panel.
- Idle cost: metrics consumers 1 (bar) before opening, 2 open, 3 with the performance subpanel, back to 1 after closing (`metrics snapshot` now reports `consumers`).
- Unit tests: `tst_dashboardLogic.qml`; `tst_lateralLogic.qml` updated for the wider subpanels. `check.sh`: 49 passed.
- Seen, not changed (P4-003 behaviour): `panels open <name> <unknown screen>` by IPC keeps the panel state on a monitor that does not exist, so nothing shows until it is closed.
- User check (2026-12-04): works well; everything they looked at is functional. `SUPER + ALT + D` added to the user's Hyprland binds at their request.

## P4-017 — Control Center

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-009, P4-010, P4-011, P4-016

**Description:**

Quick settings (§21.5–21.8).

**Acceptance criteria:**

- [x] Network, audio, Bluetooth and system blocks with subpanels, in the General Dashboard's panel.
- [x] Brightness and battery appear only with supported hardware.
- [x] System settings open installed applications, detected at runtime.

**Validation:**

- Nested run with fakes; keyboard-only walk through every block.

**Evidence:**

- [x] `modules/control-center/ControlView.qml` is the `control` view of the `dashboard` panel: sound (output and microphone level and mute), network (primary connection, Ethernet, Wi-Fi switch with Wi-Fi hardware, VPNs), Bluetooth (power switch, connected devices), screen and system blocks. A click on a block opens `audio`, `network` or `bluetooth` as a subpanel (device choice and management there).
- [x] `BrightnessService` (sysfs backlight, writes through logind `SetBrightness`, no root) and `PowerService` (UPower; low and critical alerts through `notify-send`, `power.*`). This desktop has neither, so both blocks are hidden in the real session; shown with `run-nested.sh --fake-power`.
- [x] `ApplicationService.settingsApps`: desktop category `Settings`, detected at runtime (here: Qt6 settings, nm-connection-editor, pavucontrol, Kvantum Manager, uuctl); a click launches it and closes the panel.
- Integration: `tests/integration/power-service.sh` (fake UPower, logind, sysfs and notify-send): 37 checks passed, among them alerts once per level and re-armed by charging, `power.alerts` off, brightness never 0, outside changes followed only while watched, a logind refusal reported and read back.
- Unit tests: `tst_brightnessLogic.qml`, `tst_powerLogic.qml`, `tst_controlLogic.qml`, `tst_applicationLogic.qml` (settings apps). `check.sh`: 51 passed.
- Nested run with `--fake-power`: screenshots of the view reviewed (42 % with time left, 4 % critical in red with the notification card); Tab walks the blocks, buttons and sliders with a visible focus ring; brightness written to the fake sysfs. `--check` with `--fake-power` alone and with `--fake-network --fake-bluetooth`: passed; with every fake together (`--fake-media --fake-network --fake-bluetooth --fake-power`) it passed after fixing `run-nested.sh`: `--fake-media` combined with a fake system bus failed to start (`env: -u`), because the removed variable sat between prepended assignments. Removals are now kept apart (`qs_unset`).
- Not done: arrow keys on the sliders were not pressed in that run, because without `--fake-media` they act on the user's real audio. The two-output check was not repeated for this view (same panel as P4-016).
- User check (2026-12-04): looks good. Weather did not load without `--fake-weather`: expected, nested runs send it to a closed port unless `--fake-weather` or `--real-weather` is given.

## P4-018 — Wallpaper Selector

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-003

**Description:**

Wallpaper service and selector (§20).

**Acceptance criteria:**

- [x] Wallpapers are applied with `awww` and the Wallust script, without touching rEFInd or SDDM (see Pending decisions).
- [x] Recursive scan of one configurable root, with search and hover preview; invalid images are skipped.
- [x] Persistent thumbnails, refreshed when the original changes; generation is bounded and asynchronous, checked with about 1,900 images.
- [x] One click applies to all monitors and the palette follows.
- [x] Redesign (user request, 2026-12-06; §20.1, §20.5): full-screen preview behind a carousel of slanted cards, Wallust palettes made ahead of time and shown, colour filter from them, theme change as soon as the wallpaper is shown; the Random card shows the image it will apply.
- [x] Endless carousel (user request, 2026-12-06).
- [x] User check of the redesign.

**Validation:**

- Integration test with a temporary directory and a fake apply command; the user's wallpaper changes only with agreement.

**Evidence:**

- [x] `services/wallpaper/` (`WallpaperService.qml`, `wallpaperLogic.js`), `modules/wallpaper/` (`Wallpapers.qml`, `WallpaperView.qml`, `WallpaperCard.qml`; `WallpaperCell.qml` until the redesign), module `wallpaper` in the registry, global shortcut `mao-shell:wallpapers`, launcher action, settings section `wallpaper` (`wallpaper.directory`, `wallpaper.paletteScript`, `wallpaper.pathFile`; defaults `~/Pictures/Wallpapers`, empty, empty), translations (en, es).
- Unit tests: `tst_wallpaperLogic.qml` (7: paths, scan parsing with links, duplicates, hostile names and thumbnails, stale files, batches, search with accents, `awww query`, script arguments); catalogue and launcher action tests updated.
- Integration: `wallpaper-service.sh` on a temporary folder with a fake awww and a fake palette script: recursive scan with a link to an image listed once, a broken image left out and not retried, thumbnails kept (0600), a changed image regenerated and a removed one's thumbnail deleted, `awww img` with the path as one argument and no `-o`, the path file written and read by the script, the theme follows the new palette, a `$(touch PWNED)` file name applied as data, missing and unset folders, no awww. `check.sh`: 63 passed.
- User check (2026-12-06): the selector should close after applying, and in the nested run the colours did not change (the stand-in colour script only recorded the path). Now: the selector closes once awww shows the chosen image (signal `wallpaperSet`) and stays open with the error otherwise; `run-nested.sh` runs Wallust with the user's settings but only the mao-shell template and a private cache into a palette of the nested shell's own (`MAO_SHELL_THEME_PALETTE`, new ThemeService override). Verified: an image applied over IPC in the nested run, its palette written (6 s with the user's kmeans backend), `theme status` ready (palette: wallust) with tokens rebuilt; the user's `~/.cache/mao-shell/wallust.json` unchanged (same md5). `check.sh`: 63 passed.
- User request (2026-12-06): a "Random" entry, always first, that can give any image. Done: first cell with the shuffle icon (new icon `shuffle`) and its own preview, any image shown (all, or the search matches) but the current one; selection starts on it, a search moves it to the first match; IPC `wallpaper random <query>`. Unit test `test_pickRandom`; `wallpaper-service.sh` checks random among matches, no match, and never the current one. Nested run: the Random cell first with its preview (screenshot). `check.sh`: 63 passed.
- About 1,900 images (the user's folder read only, thumbnails in a temporary cache): 1,891 images, scan 0.34 s, all thumbnails in about 95 s in the background (two workers, nice 10), 33 MB, shell RSS about 155 MB; a second scan with everything cached 0.36 s.
- Nested run (`run-nested.sh --temp-config`, F4): folder set over IPC, grid, search and the larger preview on screen; an animated GIF applied with the nested session's own awww-daemon; the stand-in colour script got the path; the user's awww cache and wallpaper unchanged.
- Not done: the real colour script (the user's `wallust_colors.sh` restarts Waybar and needs `pathFile` = `~/.config/hypr/scripts/.current_wallpaper_path`) runs only at the production switch, after showing the exact steps. The blurred Rofi copy, rEFInd and SDDM steps of the user's Rofi script are not done (decided 2026-12-02).
- User check (2026-12-06): works. Pending before closing, at the user's request: the Random entry should show (preview) the image it will apply; some design changes the user will describe.
- Redesign (2026-12-06, user request with a reference screenshot; user chose: palette shown and used as a filter, theme follows at once, palettes kept in Wallust's own cache). `modules/wallpaper/WallpaperView.qml` rewritten, `WallpaperCard.qml` replaces `WallpaperCell.qml`; `WallpaperService` palette worker, `filter(query, tone)`, `randomImage`, `paletteOf`, `tonesOf`, `swatches`, IPC `tone` and `palette`; `ThemeService.adoptPalette`; `wallpaperLogic` palette script, palette parsing, colour families and swatches. Fixed on the way: stale thumbnails were never deleted when there were more than 64 (CommandRunner's argument limits); now in chunks, at most 2,000 per scan. `run-nested.sh` now gives thumbnails, palettes and Wallust's cache private places.
- Unit tests: `tst_wallpaperLogic.qml` 12 passed (new: palettes, tones and swatches, pruning in chunks). `wallpaper-service.sh` passed with a fake Wallust: palettes made with the user's settings but not their templates, the cache given, 0600 files, failures marked and not retried, only a changed image sent again, 140 leftover files with real-length names deleted, colour families over IPC, the theme takes the palette before the palette script writes its file.
- Nested run (`run-nested.sh --temp-config`, 16 links to the user's images, read only): 16 palettes in about 95 s in the background; the carousel, full-size preview, filter swatches and palette strip on screen (screenshots); the Random card shows its pick and a new one after reopening; an applied 5780×4624 image went through awww, theme and the Wallust stand-in in under 1 s (Wallust cache hit). The user's thumbnail cache was checked unchanged (1,891 thumbnails).
- User check (2026-12-06): liked; asked for an endless carousel. Done in `WallpaperView.qml` (copies of the cards, unseen jumps, `WallpaperCard.animated`). `check.sh --only qmllint,unit,wallpaper-service` passed. While checking, `/run/user/1000` was full: Wallust's cache keeps 30 to 90 MB per large image, and two earlier nested runs had left 1.3 GB each there; their folders were deleted. A full disk made the path file write fail ("could not save its path") in the nested run.
- User decisions (2026-12-06): Random keeps its pick while the selection passes over it; Wallust's cache is not kept, only each image's resulting palette. Done: the palette worker runs Wallust with a temporary cache, deleted after each image, and keeps `<key>.json` and `<key>.wallust` (Wallust's final palette, about 450 bytes); without a palette script, applying runs `wallust cs` on it (measured 12 ms, against about 2 s for `wallust run` without a cache; checked that Wallust's cache without its large backend file is not used). Failed palettes found at start are tried once more per run. The nested stand-in empties its Wallust cache after each run. The user's `~/.cache/wallust` (4.2 GB from their own use) has no files from mao-shell runs today. `wallpaper-service.sh`: temporary cache used and not kept, small palette kept, a past failure tried again once after a restart, only once; `check.sh --only qmllint,unit,shell,wallpaper-service` passed.
- User check (2026-12-06): approved and closed ("de momento lo cerramos, está muy bien"). Further visual changes go to the Phase 5 design notes.

## P4-019 — Settings Window

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-001, P4-003

**Description:**

The settings window (§34.2, §34.4) and its first sections. Decided 2026-12-04: a normal Hyprland window (`FloatingWindow`) in `modules/settings/`, with a section list on the left and the section on the right. Other sections are P4-026 to P4-029.

**Acceptance criteria:**

- [x] One window, opened from the Launcher search, the Control Center, a global shortcut and IPC (`settings open [section]`); opening it again focuses the same window.
- [x] Section list with keyboard navigation and a search over the settings.
- [x] Sections: language, accessibility, weather and system integration (battery alerts).
- [x] Every change is validated and saved by `ConfigService` at once (no save button); invalid input is explained and not saved.

**Validation:**

- Headless test of each setting (value saved, invalid value refused); persistence across restart; keyboard check in a nested run.

**Evidence:**

- [x] `modules/settings/` (`Settings.qml` with a `FloatingWindow`, `SettingsView.qml`, `SettingField.qml`) and `SettingsService` with the catalogue in `settingsLogic.js`. Entries: Launcher results, the dashboard's quick action (now shown), a button in the Control Center's system block, the shortcut `mao-shell:settings`, IPC `settings open <section>`.
- Integration: `tests/integration/settings-service.sh`: every setting saved, every kind of invalid value refused with its key, file contents checked, search in both languages and on option texts, values kept across a restart.
- Unit tests: `tst_settingsLogic.qml` (7). `check.sh`: 53 passed. `run-nested.sh --check` passed.
- Nested run: the window tiles as a normal window; opened on a section by IPC; closed from Hyprland, which closes it in the service; opening it again keeps one window. In the Launcher, "bater" listed the three battery settings and Enter opened the system section with the focus on the field. Typing 60 showed "out of range" and kept 20; 20 was saved. Screenshots reviewed.
- Not verified: raising an open window that is behind another window (only one window existed in the nested session).
- User check (2026-12-04): works well.

## P4-026 — Notification Settings

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-013, P4-019

**Description:**

Settings section for notifications (§22.7, P4-013).

**Acceptance criteria:**

- [x] Cards (popups, maximum shown), Do Not Disturb schedule, critical exception and application exceptions.
- [x] Rules by application (kind and importance), listing the applications seen in the history.

**Validation:**

- Headless test of each setting; nested check of the section.

**Evidence:**

- [x] Section `notifications` in `settingsLogic.SECTIONS`: `popups`, `maxCards` (1–6), `dnd.scheduled`, `dnd.from`/`dnd.to` (kind `time`), `dnd.allowCritical`, `dnd.exceptions` (kind `apps`, one switch per application) and `rules` (kind `rules`, importance and kind per application, "Automatic" removes it).
- Integration: `settings-service.sh` now also saves every notification setting and refuses a bad time, an empty application and an invalid rule; the file holds exactly the valid values.
- Unit tests: `tst_settingsLogic.qml` (10), including list objects from typed QML arguments, which the first nested run showed were refused as arrays. `check.sh`: 53 passed.
- Nested run with three test notifications (Steam, Thunderbird, Signal) on the private bus: the section lists the three applications; an exception and two rules set over IPC show as the selected switch and buttons; the switches line up with the others. Screenshots reviewed.
- Not verified on screen: clicking the rule buttons (same `apply` path as IPC, covered by the tests).
- User check (2026-12-04): likes the approach; three test notifications sent to the private bus of the user's nested session.

## P4-027 — Icon Settings

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-002, P4-019

**Description:**

Settings section for icons: replaced icons and return to the base ones (`IconService`, P4-002).

**Acceptance criteria:**

- [x] Every icon with its current look; replace it with a file and return to the base one.
- [x] Invalid files are refused with an explanation.

**Validation:**

- Headless test with temporary icon files; nested check.

**Evidence:**

- [x] Section `icons` (`icons.custom`, and `icons.base` edited by `modules/settings/IconEditor.qml`): a grid of every icon, a dot on those using the user's file; the chosen one shows its state, "Use the base icon"/"Use my file" and a path field to replace it.
- [x] `IconService.importFile(name, path)`: absolute or `~/` path to an `.svg`, read, checked with `problem()` and only then written to `$XDG_CONFIG_HOME/mao-shell/icons/<name>.svg`; `importState` and IPC `icons importFile`/`importState`.
- Unit tests: `tst_iconOverrideLogic.qml` (7, with `importPath` and `problemKey`), `tst_settingsLogic.qml` (11). `check.sh`: 53 passed.
- Nested run (`--temp-config`, so the copy went to the temporary config): a star SVG replaced `volume` (shown in the grid and in the bar); an SVG with a script was refused with `settings.icons.error.script`. Screenshot reviewed.
- Not verified on screen: typing a path and pressing Replace (same `importFile` call as IPC).
- User check (2026-12-04): reviewed in the nested session; everything seen works.

## P4-028 — Bar and Widget Settings

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P2-004, P4-019

**Description:**

Settings section for the bars and their widgets (§8, §9).

**Acceptance criteria:**

- [x] Each bar's visibility; widgets added, removed and moved between sections; widget options that exist.
- [x] Changes apply live and survive a restart.

**Validation:**

- Headless test of the bar configuration; nested check on two outputs.

**Evidence:**

- [x] Section `bars` in `settingsLogic.SECTIONS`: `bars.<edge>.visibility` (choice) and `bars.<edge>.widgets` (kind `widgets`, edited by `modules/settings/WidgetEditor.qml`): widgets by section with up/down (crossing into the next section), show, remove, options from the registry, move to another bar that fits, and add any type that fits.
- [x] The widget registry moved from `modules/bar/widgetLogic.js` to `core/widgetRegistry.js` (services never depend on modules), with `limits` for the options. Editing steps and the check in `services/config/barSettingsLogic.js`; `SettingsService.editWidget` and IPC `settings editWidget <edge> <op> <id> <json>`.
- Unit tests: `tst_barSettingsLogic.qml` (7), `tst_settingsLogic.qml`, `tests/core/tst_widgetRegistry.qml`. Integration: `settings-service.sh` adds, moves, hides, sets an option, moves to another bar and removes over IPC, refuses a wrong bar, an out-of-range option, a duplicate id and an unknown type, checks the file and the values after a restart. `check.sh`: 53 passed.
- Nested run with a second (headless) output: the section renders; moving the clock to the left bar with seconds and hiding the bottom bar showed at once on the second monitor. Screenshots reviewed.
- Not verified on screen: the option rows and "Move to" buttons of a chosen widget (same `editWidget` path as IPC, covered by the tests).
- User check (2026-12-04): everything works as it should.

## P4-029 — Shortcut Settings

- **Status:** COMPLETED
- **Priority:** LOW
- **Dependencies:** P4-019

**Description:**

Read-only list of mao-shell's global shortcuts and the user's Hyprland binds, with conflicts (§29).

**Acceptance criteria:**

- [x] Each mao-shell shortcut with the key bound to it in Hyprland, or none.
- [x] Conflicts shown; nothing is written to the Hyprland configuration.

**Validation:**

- Headless test with a fake bind list; nested check.

**Evidence:**

- [x] `services/hyprland/BindService.qml` (logic in `shortcutLogic.js`: `parseBinds`, `scanLua`, `conflicts`, `overview`) and section `shortcuts` (`modules/settings/ShortcutList.qml`): each shortcut with its keys and state, how to write a bind, the keys used twice and every Hyprland bind on request. With Hyprland 0.57's Lua configuration the live binds do not name their target, so the keys are read from the configuration files and confirmed against the live binds.
- Unit tests: `tst_bindReview.qml` (5, fake bind list and fake Lua files), `tst_settingsLogic.qml`. Integration: `bind-service.sh` with a fake `hyprctl`: Lua files through `require`, bound/conflict/inactive/unbound, a missing required file, a conf bind list, unreadable output and no `hyprctl`; the configuration files are unchanged. `check.sh`: 55 passed.
- Nested run: the section lists the nested binds (SUPER + C, SUPER + SPACE and F1, F2, F3, SUPER + ESCAPE; Settings without keys); a `hyprctl reload` of the nested Hyprland read the binds again. Screenshot reviewed.
- Read-only check of the real configuration (headless shell, real `hyprctl binds -j` output saved to a file): 10 files read, `SUPER + ALT + D` found for the dashboard and active, no conflicts among 57 binds.
- Not done: changing shortcuts from the window (§29.2); this task is read only.
- User check (2026-12-04): works well.

## P4-020 — Desktop Edit Mode

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-003, P4-019

**Description:**

Visual widget editing (§6.3).

**Decisions (user, 2026-12-06):** edit mode is entered from a dashboard quick action and a button in Settings → Bars; it is left with Escape or a "Done" button. Removing a widget is immediate and offers "Undo" for a few seconds, with no dialog.

**Plan:** the list steps of the settings editor (P4-028, `barSettingsLogic.js`) are reused, with two new ones: place a widget at a section and position of any bar (drag-and-drop) and put a removed widget back (undo). Resizing is limited to widgets with a width setting (window title and media: `maxWidth` within its limits). While editing, every bar is shown at full size (also hidden and auto-hide ones, without changing what they reserve), widgets show an outline and take no clicks, and a central edit panel on the focused monitor holds bar visibility, add (new types and hidden widgets), the selected widget's actions (hide, remove, size, settings, move to a bar) and Done. Keyboard: Tab and Shift+Tab select widgets, arrows move the selected one, Ctrl+arrow moves it to the bar on that side, Delete removes it, H hides it, + and - resize it, Enter opens its settings.

**Acceptance criteria:**

- [x] Entering and leaving is explicit; controls appear only in this mode.
- [x] Add, remove, enable, reorder, resize within limits and move widgets between bars, with drag-and-drop and a keyboard alternative.
- [x] Bars can be shown or hidden; widget settings are reachable.
- [x] Changes persist through the configuration service; an incompatible drop is refused.
- [x] User check (drag-and-drop and keyboard on screen).

**Validation:**

- Unit tests of the list operations; nested run on two outputs; manual drag check by the user.

**Evidence:**

- `services/layout/EditModeService.qml` (IPC `editmode`); `barSettingsLogic.js`: `place`, `reinsert`, `itemAt`, `sizeOption`, `selectionOrder`; registry `size` (window title and media); `SettingsService.editWidget` ops `place` and `insert`; `modules/bar/EditLayer.qml`, `EditPanel.qml`, `editLogic.js`; `BarFrame` (bars shown, full input, dimmed desktop, keyboard on the edit monitor), `WidgetHost` (outline, no panels), `BarEdge` (hit testing); quick action `editBars`; button in Settings → Bars; translations (en, es).
- Unit: `tst_barSettingsLogic.qml` (+5: size option, place on the same bar and on another one with hidden widgets kept in place, refused drops, undo of a removal and its refusals, selection order), `tst_widgetRegistry.qml` (size validation), `tst_editLogic.qml` (5: bar under a point with its reach, sections by thirds, drop point with zero-size widgets, keys, visibility cycle), `tst_dashboardLogic.qml`.
- Integration: `edit-mode.sh` (headless, default bars): edits refused outside edit mode with nothing saved, select and unknown widgets, place inside a bar and to another bar with the selection following, a bar the widget does not fit refused with nothing changed and the reason kept, remove with the next widget selected, undo back in its place, nothing more to undo, undo refused once the id is used again, leaving clears everything. Full `check.sh`: 69 passed.
- Also fixed: the probe waits of `bluetooth-service.sh` and `network-service.sh` ran their IPC call once instead of on every retry (it failed when the shell started a little slower).
- Nested run (screenshots reviewed): the panel in the middle of the monitor with the selected widget, size control for the window title (360 px), bar visibility, Add and "Player removed · Undo"; with a second (headless) output, its bars are outlined and dimmed without a panel. A removal not undone within the time stays removed (put back with Add).
- Not verified by me: dragging with the pointer and the keys (they need real input), widget settings from the panel.
- User check (2026-12-06): drag-and-drop, the panel and the keys work as described.

## P4-021 — Layout Profiles

- **Status:** COMPLETED
- **Priority:** LOW
- **Dependencies:** P4-020

**Description:**

Saved widget distributions (§6.4).

**Plan:** a profile is a copy of the four bars (visibility and widgets), kept in the configuration as `layouts.profiles` with `layouts.active`; `services/layout/layoutLogic.js` and `LayoutService.qml` (IPC `layouts`). Managed at the top of Settings → Bars. Applying a profile or the default replaces the bars at once; when the bars show a layout that is saved nowhere it asks first, since it would be lost.

**Acceptance criteria:**

- [x] Save, rename, duplicate, delete, switch and restore the default.
- [x] Names are validated; an invalid profile is never applied; deleting asks for confirmation.
- [x] User check.

**Validation:**

- Unit and headless integration tests, including corrupt profiles.

**Evidence:**

- `services/layout/layoutLogic.js`, `LayoutService.qml` (IPC `layouts`); `ConfigService.setAll` and `defaultValue`; `layouts` in `config/defaults.json`; `modules/settings/LayoutEditor.qml` (field `layouts.profiles`, read only in the catalogue); translations (en, es).
- Unit: `tst_layoutLogic.qml` (5: names, snapshots, save and list with the limit, rename, duplicate, delete and update without changing the arguments, invalid profiles: unknown type, wrong bar, repeated id, bad visibility, no bars, non-object entries), `tst_settingsLogic.qml` (the field and its refusal).
- Integration: `layout-profiles.sh` (headless): save with names checked and a `$(touch PWNED)` name kept as data, rename, duplicate; an unsaved change makes apply and restore ask (refused headless, bars unchanged); after saving it, apply without asking in both directions, restore the default, update; deleting asks; corrupt profiles written into the configuration file are listed as invalid and never applied, with the bars unchanged.
- Nested run (screenshot reviewed): Settings → Bars shows the layouts with "In use, changed", Save changes, Apply, rename, duplicate and delete, and the unsaved notice.
- Not verified by me: the confirmations and renaming on screen (they need clicks and typing).
- Fixes after the first user checks: two sample layouts were identical, so switching showed nothing, and Apply was off without saying why; a layout matching the bars now says "Same as the bars now". Applying a layout with the bottom bar hidden covered the whole desktop with the frame colour: the frame's hole touched the window edge and was filled (a Phase 2 bug, also with a bottom bar hidden from settings); the outer path now reaches one pixel past the window. Screenshots reviewed with the bottom bar hidden, and with top and bottom hidden.
- User check (2026-12-06): switching, saving, renaming, duplicating and deleting work as they should.

## P4-022 — Screenshot Integration

- **Status:** COMPLETED
- **Priority:** LOW
- **Dependencies:** P4-016, P4-019

**Description:**

flameshot from the dashboard and a shortcut (§24).

**Acceptance criteria:**

- [x] Dashboard action, configurable destination folder and open-folder shortcut.
- [x] Hidden when flameshot is missing; the user's flameshot configuration is not modified.
- [x] User check.

**Validation:**

- Integration test with a fake flameshot; manual check by the user.

**Evidence:**

- `services/screenshot/` (`ScreenshotService.qml`, `screenshotLogic.js`); dashboard quick actions `screenshot` and `screenshotFolder`; global shortcuts `mao-shell:screenshot` and `mao-shell:screenshot-folder`; settings section `screenshot` (`screenshot.directory`, default empty; `screenshot.copy`, default true); IPC `screenshot`; translations (en, es, including the missing `settings.shortcut.wallpapers`).
- Environment: flameshot 15.0.0 installed, no `~/.config/flameshot` (defaults); the user's Print binds run `flameshot gui -c`, `flameshot gui` and `flameshot full -c` and are not changed. `xdg-user-dir PICTURES` is `~/Imágenes`, so the default folder is `~/Imágenes/Screenshots` (it already exists).
- Unit: `tst_screenshotLogic.qml` (3: folder default and setting, unusable settings not replaced, capture arguments and delay limits, scripts take arguments); `tst_settingsLogic.qml` catalogue updated.
- Integration: `screenshot-service.sh` with a fake flameshot, xdg-open and xdg-user-dir: default folder from the pictures folder, region and full arguments with the folder as one argument, clipboard on and off, folder created, a `$(touch PWNED)` folder used as data, unknown mode refused, open with xdg-open and `~` expanded, no flameshot configuration created, unavailable without flameshot. `check.sh --only qmllint,shell,unit,screenshot-service`: passed.
- Not verified by me: a real flameshot capture (it would open on the user's screen); the dashboard buttons on screen.
- User check (2026-12-06): works. The capture takes a moment longer from the dashboard: the 400 ms wait for the dashboard to close plus flameshot's cold start (no flameshot running in the background).

## P4-024 — Clipboard History

- **Status:** COMPLETED
- **Priority:** LOW
- **Dependencies:** P4-003, P4-019

**Description:**

Clipboard interface on the installed cliphist (§26). Added 2026-12-02 (user decision).

**Decisions (user, 2026-12-05):** mao-shell runs its own watchers (pause, limit, password copies skipped); the user's two autostart watchers are removed only at the production switch, with authorization, and until then mao-shell starts none where they record. The launcher shows the history only with the prefix `v `.

**Acceptance criteria:**

- [x] Text and images with preview and search; copy again, delete one, clear with confirmation; available in launcher search.
- [x] Configurable limit and pause, as far as cliphist allows; the existing `wl-paste` watchers are not duplicated or changed without authorization.
- [x] Contents are never logged and are passed through standard input, not command lines.
- [x] Without cliphist the section is unavailable.

**Validation:**

- Integration test with a temporary cliphist database; the user's history is never read or changed by a test.

**Evidence:**

- [x] `services/clipboard/` (`ClipboardService.qml`, `clipboardLogic.js`), launcher mode `v ` with preview, quick actions (open, pause/resume, clear), settings section `clipboard` (`clipboard.recording`, `clipboard.maxItems`), defaults in `config/defaults.json`.
- Unit tests: `tst_clipboardLogic.qml` (6: list parsing with images and hostile text, filter, ids, limits, scripts take arguments), `tst_launcherActions.qml` (clipboard actions; none to pause while the user's own watchers record).
- Integration: `clipboard-service.sh` with the real cliphist on a temporary database and fake wl-copy: listing, text and image preview (0600 file), copy again with the exact contents (including `$(touch PWNED)`, nothing run), unknown and hostile ids refused, delete one, clear refused without a confirmation, no contents in the log, unavailable without cliphist. `check.sh`: 61 passed.
- Nested run (temporary database; the user's watchers on their own display untouched): copies made in the nested display were stored, one copied with `wl-copy --sensitive` was not; pausing stopped the watchers and a copy made meanwhile was not stored, not even when recording resumed (the first run stored it: fixed by skipping each watcher's first call).
- Not verified by me: the `v ` view on screen, accepting the clear confirmation (needs a click), a real password manager copy.
- Incident: while checking that nothing had leaked, one command counted matching lines in the user's real history (`cliphist list | grep -c`); only a number was printed, no contents. Reported to the user.
- User check (2026-12-05): launcher `v ` view with text and image previews, search, copy again, delete, clear with confirmation, pause and limit in Settings: everything works as described.

## P4-025 — Files and Trash

- **Status:** COMPLETED
- **Priority:** LOW
- **Dependencies:** P4-016

**Description:**

Files section in the dashboard (§25). Added 2026-12-02 (user decision).

**Acceptance criteria:**

- [x] Recent files when a reliable source exists; open a file, its location and the default file manager.
- [x] Trash list and restore following the freedesktop trash specification; permanent deletion needs confirmation and never leaves the trash directory.
- [x] File names are data and are not logged.
- [x] User check.

**Validation:**

- Integration test on a temporary home and trash; the user's trash is never changed.

**Evidence:**

- Environment: `~/.local/share/recently-used.xbel` exists (kept by the user's applications); home trash in `~/.local/share/Trash` with `directorysizes` (KIO); gio 2.90 without gvfs, so `gio trash --list` fails ("operation not supported") and the specification is followed directly. The default application for folders is `kitty-open.desktop`, so "open folder" and the file manager open what the user chose there. Only the number of items in the user's trash was read (67); no names.
- `services/files/RecentFileService.qml`, `recentLogic.js`, `TrashService.qml`, `trashLogic.js`; `modules/dashboard/FilesView.qml` (subpanel `files`) and a Files block in `GeneralView.qml`; translations (en, es); `run-nested.sh` gives the shell a sample trash and recent list (`MAO_SHELL_TRASH_DIR`, `MAO_SHELL_RECENT_FILE`).
- Unit: `tst_recentLogic.qml` (4: xbel parsing with entities, escapes, hosts, schemes, duplicates and dates; paths; entries; existence output) and `tst_trashLogic.qml` (7: trash directory, names, original paths with `..` and control characters, directorysizes names, list parsing, errors, scripts guarded).
- Integration: `files-trash.sh` on a temporary home and trash: recent files newest first with missing and remote ones left out and a `$(touch PWNED)` name as data; trash listed newest first with broken items left out; a folder and a hostile name restored into new folders, `info/` and `directorysizes` updated; restoring over an existing file refused with both kept; no original path and unknown names refused; delete and empty refused headless (no confirmation) with nothing deleted; then the delete and empty scripts read from `trashLogic.js` and run directly: `..` names and a directory that is not a trash refused (exit 5), one item deleted, the trash emptied, everything outside it kept. `check.sh --only qmllint,shell,unit,files-trash`: passed.
- Not verified by me: the view on screen and the confirmations (they need a click).
- Fix after the first user check: the view was 420 px wide inside a 380 px subpanel, so the row buttons were drawn outside it; it now takes the subpanel's width.
- User check (2026-12-06): recent files, file manager, restore, delete and empty with confirmation: everything works.

## P4-023 — Phase 4 Review and Completion

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-001 to P4-022, P4-024 to P4-029

**Description:**

Verify the ROADMAP Phase 4 completion criteria and record the phase as complete.

**Acceptance criteria:**

- [x] All P4 tasks are completed with evidence.
- [x] ROADMAP Phase 4 completion criteria are verified one by one.
- [x] `check.sh --runtime` passes on a clean tree.
- [x] Phase 5 prerequisites are confirmed.

**Validation:**

- Clean validation run and review of all P4 evidence.

**Evidence:** Phase 4 completion report (2026-12-06; Quickshell 0.3.2, Qt 6.12.0, Hyprland 0.57.2).

- **Tasks:** P4-001 to P4-022 and P4-024 to P4-029 are `COMPLETED`, each with recorded evidence; every one with a surface has a check by the user on screen (P4-001, translations, was validated with a nested screenshot). Their evidence was reviewed, not re-executed beyond the runs below.
- **Clean validation run:** the working tree was clean at `ed7dd5d`. `scripts/check.sh --runtime` gave 72 passed, 0 failed: qmllint (192 QML, 54 JS), `bash -n` ×37, ShellCheck (37 scripts), 485 unit test results in 56 files, 31 integration tests and the runtime check (nested Hyprland, hotplug).
- **Found during the review and fixed first:** the probe waits of `bluetooth-service.sh` and `network-service.sh` called IPC once instead of on every retry (`85677ab`); a hidden bottom bar filled the desktop with the frame colour (`08fab42`, from Phase 2); a translation lookup with an empty widget type in the edit panel (`ed7dd5d`).
- **Completion criteria:**
  - *Core interactions work end to end:* launcher, overlays and panels, dashboard and Control Center, bar dashboards (performance, audio and media, network, Bluetooth, updates, notifications, tray, clock and weather), power menu, settings window and its sections, wallpapers, command mode, quick actions, clipboard, screenshots, files and trash, edit mode and layouts: each through its service, with an integration test and the user's check.
  - *UI state stays synchronized with the system:* services follow events (PipeWire, MPRIS, NetworkManager, BlueZ, notifications and tray on D-Bus, Hyprland events, file changes); the integration tests change the fake or private backend from outside and see the shell follow; lists that are not watched (recent files, trash) are read again when shown.
  - *User actions give feedback:* confirmations before every destructive or session action (log out, power, trash, clipboard clear, layout loss and deletion), translated error messages for refusals, busy states, undo for widget removal.
  - *Errors and missing capabilities are communicated:* tests without BlueZ, NetworkManager, logind, UPower, cliphist, flameshot, awww, xdg-open, Wallust or network access show "unavailable" states or hidden actions, and the shell keeps working.
  - *Monitor configurations:* the runtime check adds and removes outputs; P4-003 was checked with hotplug, edit mode with a second output, and bars, panels and the dashboard follow the focused monitor.
- **Phase 5 prerequisites:** Phase 4 is complete; the design notes the user left for later are in §11 ("Design notes for Phase 5"); the features moved to Phase 5 on 2026-12-02 are listed in ROADMAP Phase 5. Phase 5 is planned in detail when it starts.
- **Left for the production switch** (out of scope, authorized separately): replacing Waybar, rofi and dunst, becoming the tray watcher, the user's cliphist watchers and the real wallpaper colour script, the proposed binds, and rechecking in the real session the arrow flicker seen only in the nested one (P4-007).


---

# 12. Future Phase Planning

Future phases are intentionally not broken down into implementation tasks.

Their planning status will be updated when the project is ready to begin them.

| Phase | Name | Planning status |
|---|---|---|
| P5 | Visual Refinement | NOT PLANNED |
| P6 | mao Assistant | NOT PLANNED |
| P7 | Reliability and Optimization | NOT PLANNED |
| P8 | Installation and Release | NOT PLANNED |

Before starting a future phase:

1. Review its objectives in `ROADMAP.md`.
2. Inspect the current implementation.
3. Identify dependencies and architectural constraints.
4. Define detailed tasks and acceptance criteria.
5. Identify relevant validation procedures.
6. Update this document before implementation begins.

---

# 13. Task Lifecycle and Agent Responsibilities

The development agent must maintain this document as work progresses.

### Before starting a task

- Confirm that its dependencies are satisfied.
- Review relevant project documentation.
- Inspect the current implementation.
- Confirm that its scope and acceptance criteria are clear.
- Mark the task `IN_PROGRESS`.

### During implementation

- Keep changes focused on the task.
- Avoid unrelated refactoring.
- Record relevant technical decisions.
- Identify blockers as soon as they appear.
- Do not silently expand the task scope.

### After implementation

- Mark the task `VALIDATION`.
- Execute the required validation procedures.
- Resolve identified issues or document blockers.
- Record relevant evidence.
- Update related documentation.

### On completion

- Verify all acceptance criteria.
- Mark the task `COMPLETED`.
- Update phase progress.
- Update `CHANGELOG.md` when the changes warrant a project history entry.
- Keep the roadmap and task tracking consistent.

### When blocked

- Mark the task `BLOCKED`.
- Explain the blocking condition.
- Identify the required decision, dependency or corrective action.
- Do not claim completion while the blocker remains unresolved.

## 13. Progress Reporting

At meaningful checkpoints, provide a concise progress report containing:

- Active phase.
- Current task.
- Completed tasks.
- Pending tasks.
- Blocked tasks.
- Validation results.
- Relevant risks.
- Recommended next task.

Progress reports must reflect repository evidence rather than assumptions.

## 14. Change Management

Tasks may be added, modified, split, merged or cancelled when implementation experience justifies it.

Changes must:

- Preserve stable task identifiers where possible.
- Document relevant scope changes.
- Maintain dependency consistency.
- Update phase progress.
- Remain consistent with `ROADMAP.md`.
- Respect approval requirements in `AGENTS.md`.

A cancelled task must remain identifiable in project history rather than having its identifier silently reused.

## 15. Definition of Done

A task is complete only when:

1. Its implementation satisfies the stated objective.
2. All applicable acceptance criteria pass.
3. Required validation has been performed.
4. No unresolved critical issue remains within its scope.
5. Relevant documentation has been updated.
6. The task status and evidence are recorded.

A phase is complete only when all required tasks and the corresponding milestone criteria in `ROADMAP.md` are satisfied.

---

## 16. Guiding Principle

**Plan the next phase in detail, execute in small verifiable steps, and keep the project state synchronized with reality.**

This task tracker is the operational source of truth for mao-shell development.