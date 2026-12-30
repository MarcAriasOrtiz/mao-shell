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
| P5 | Visual Refinement | COMPLETED | 100% (34 of 34 tasks); P5-035 (0.5.1), P5-036 (0.5.2) and P5-037 (0.5.3) follow it |
| P6 | mao Assistant | IN PROGRESS | 22% (2 of 9 tasks), §12.1 |
| P7 | Reliability and Optimization | NOT PLANNED | P7-001 brought forward (user decision 2026-12-28; steps 1 to 3 in 0.5.3, without the history) |
| P8 | Installation and Release | NOT PLANNED | — |

Progress percentages must reflect completed tasks in the relevant phase, not estimated effort or elapsed time.

A phase must not be treated as complete until its milestone requirements in `ROADMAP.md` have been satisfied.

---

# 7–11. Completed Phases — P0 to P4

P0 Project Foundation, P1 Core Architecture, P2 Shell Foundation, P3 System Integrations and P4 Core User Experience are COMPLETED. Their tasks, acceptance criteria and evidence are in `TASKS_ARCHIVE.md` (§7 to §11, unchanged). Completed phases are moved there when the next phase starts.

---

# 12. Active Phase — P5: Visual Refinement and Customization

**Objective:** A visually cohesive, distinctive and customizable shell (`ROADMAP.md` Phase 5), with the animations and widgets the user asked for first.

**Phase status:** IN PROGRESS (planned 2026-12-06).

**Planning inputs** (inspected 2026-12-06, read-only):

- **Present:** `cava` 1.0.0, `hyprlock` (the user's current lock, with its own `/etc/pam.d/hyprlock`), PAM services `login` and `system-auth`. No `hypridle` running.
- **Quickshell 0.3.2 provides:** `WlSessionLock` and `Quickshell.Services.Pam` (lock screen), `ToplevelManagement` (open windows), `IdleInhibitor` and `IdleNotify`, `BackgroundEffect`, Hyprland events (keyboard layout).
- **Theme today:** one easing curve and three durations in `themeLogic.js`, zeroed with reduced motion; panels slide and fade, little else moves.

**Decisions (user, 2026-12-06):**

- Order: animations and new widgets first; then the design pass section by section and the visual profiles; then the lock screen and the other features moved here.
- Bars: on hover, the bar's edge bulges in a soft round shape where the pointer is, and what is under it rises a little (`COMPONENT_SPECS.md` §5.4).
- New widgets: power menu button, weather, quick utilities (screenshot, clipboard, Do Not Disturb, keep the screen on, keyboard layout), open applications (an icon for each running program), a quick application menu, and the audio visualizer drawn as part of the bottom bar's own shape (§9, §12).
- Animations everywhere, above all in the bars: widgets, panels and dashboards, launcher, notifications, wallpaper and palette changes. Always with reduced motion and an option to turn them off.

**Principles for this phase:**

- Motion comes from theme tokens (durations, curves, springs), never from numbers in modules; reduced motion and "no animations" are honoured everywhere.
- Animations run only while their surface is shown, and cost nothing while hidden.
- New widgets use existing services; new system access (cava, idle inhibition, keyboard layouts, open windows) goes into services.
- Each visual change gets the user's check on screen; design notes are added here as the user gives them.

**Out of scope:** the production switch (still a separate, authorized step); mao Assistant (Phase 6); diagnostics and disk cleanup (Phase 7).

**Design notes** (visual changes the user leaves for later; each section gets its pass in P5-012):

- Wallpaper selector (P4-018): some visual changes the user will describe ("algo más loco").

**Task order:** P5-001 → (P5-002 to P5-005) → (P5-006 to P5-011, P5-022) → P5-023 → P5-012 (with P5-024, P5-025, P5-026) → (P5-013 to P5-016, P5-027) → (P5-017 to P5-020, P5-030) → (P5-031 to P5-033) → P5-034 → P5-021.

## P5-001 — Motion Foundation

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P4-023

**Description:**

Shared motion tokens and helpers for every animation of the phase (`COMPONENT_SPECS.md` §1.2, §8.8).

**Acceptance criteria:**

- [x] Theme tokens for organic and elastic motion: durations, curves and spring settings, with "reduced" and "off" levels from the accessibility settings.
- [x] Reusable behaviours for the common cases (appear, disappear, value change, press, hover), used by components instead of their own numbers.
- [x] An animation setting (full, reduced, off) in Settings → Accessibility.
- [x] User check (2026-12-06, together with P5-002).

**Validation:**

- Unit tests of the token levels; nested run comparing the three levels; user check.

**Evidence:**

- `themeLogic.js`: `motionLevel` and the tokens `motion`, `fadeDuration`, `elasticOvershoot`, `spring`, `damping`, `staggerDelay`; `ThemeService` adds `animations`, `moving`, `easingElastic`, `easingExit`. Setting `accessibility.animations` (default true) beside `accessibility.reducedMotion`, which keeps its meaning (nothing moves), now with short fades.
- `components/motion/`: `MoveAnimation`, `FadeAnimation`, `ColorFade`, `ElasticAnimation`, `SpringFollow`. Every existing animation in `components/` and `modules/` now uses them (16 files), except the wallpaper preview's cross-fade sequence.
- Unit: `tst_themeLogic.qml` (+1: the three levels). Integration: `theme-service.sh` (reduced keeps 120 ms fades; full; animations off makes everything instant; back on). Full `check.sh`: 71 passed.


## P5-002 — Reactive Bars: Hover Bulge

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P5-001

**Description:**

The bar's edge bulges in a soft round shape toward the desktop where the pointer is, and the widget under it rises a little; it settles back when the pointer leaves (§5.4, user decision 2026-12-06).

**Acceptance criteria:**

- [x] The frame shape, its input region and blur follow the bulge on every bar and orientation, without covering windows beyond it.
- [x] Intensity configurable in Settings → Animations (swelling, icon rise and growth, width); off with reduced motion.
- [x] No cost while the pointer is away; smooth on the target monitor (frame time measured).
- [x] User check (2026-12-06: "está muchísimo mejor así", the sliders approved).

**Validation:**

- Unit tests of the bulge geometry; nested run with screenshots on each bar; user check.

**Evidence:**

- `barLogic.js`: `bulge`, `bulgeCenter`; `BarEdge.pointerAlong`; `BarFrame`: the hole drawn as one path with a swelling per edge (`Swell`), springs on amplitude and centre; `WidgetHost`: lift under the pointer. Setting `bars.hover` (Settings → Bars, "Hover effect"), translations.
- The input region is not changed (the swelling is drawn only), so it takes no clicks from the windows below; blur follows the surface's alpha through the existing layer rule.
- Unit: `tst_barLogic.qml` (+2: sizes per strength and motion level, centre kept inside the straight part). Full `check.sh`: passed.
- Nested run with a virtual pointer (nested compositor only; Hyprland's cursor warp gives no motion events): the swelling follows the pointer on the top, left and right bars and goes away when it leaves; on the bottom bar the player's hover panel opens over it. Screenshots reviewed.
- Not verified yet: frame time on the real monitor; the capture stopped when the nested window was not shown on screen.
- Third request (2026-12-06): a softer deformation and a panel to choose the intensity. New settings section Animations (the Animations switch moved there from Accessibility) with sliders `bars.hover.swell`, `lift`, `zoom` (0 to 100 %) and `width` (50 to 200 %), replacing the off/subtle/strong choice; softer defaults (2.1 px rise, 9 % growth) and a lens 1.5 times wider than the swelling; one presence value drives swelling and lens. Settings fields `number` with `slider: true` show a slider. Unit: `tst_barLogic.qml` (settings to sizes, limits, lens without swelling), `tst_settingsLogic.qml` (section). Nested run: the new section and the softer lens on the top bar (screenshots reviewed).
- Second request (2026-12-06): the effect on each icon and character instead of whole widgets. A bar lens shader (`assets/shaders/barlens.frag`, compiled `.qsb` committed, checked by `check.sh` `shaders`) lifts and magnifies every pixel near the pointer; `WidgetHost`'s widget lift was removed. Unit: `tst_barLogic.qml` (+1: point on the perimeter, lens weight on each bar and in a corner). Nested run with a virtual pointer: on the top bar, the icons and percentages next to the pointer grow and drop toward the desktop and the rest stay as they were (screenshot reviewed).
- First user check (2026-12-06): it did not reach the corners and felt like one swelling per bar. Redone as one swelling for the whole frame: the hole's border is a closed path with its corner arcs, and the swelling slides along it, round the corners, from one bar to the next. Unit: `tst_barLogic.qml` (perimeter, nearest point, swelling shape, wrap-around). Nested run with a virtual pointer: the swelling follows on the right bar; the corner captures were covered by the clock's hover panel or stopped when the window was not shown.
- Frame time (2026-12-06), nested run on the target monitor with `QSG_RENDER_TIMING=1` and a virtual pointer sweeping the four bars and two corners: 454 frames, sync plus render at most 3 ms (average 0.07 ms), the rest of each frame waiting for vsync; 2 frames in the 3 s after the pointer left, so nothing runs while it is away. Not measured in the production session (not switched yet).


## P5-003 — Bar Widget Animations

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P5-001

**Description:**

Widgets react and change smoothly: animated values (volume, metrics, counts), hover and press reactions, workspace indicator morphing, appearing and disappearing widgets.

**Acceptance criteria:**

- [x] Every bar widget uses the shared behaviours; numbers and meters move instead of jumping.
- [x] Hover and press feedback on every clickable widget.
- [x] Nothing animates while its bar is hidden or retracted.
- [x] User check (2026-12-06).
- [x] Mouse wheel over the sound widget changes the volume (the microphone's over its icon) and over the workspaces switches workspace (user request, 2026-12-06).

**Validation:**

- Nested run with each widget; user check.

**Evidence:**

- Wheel (user request, 2026-12-06): `wheelLogic.js` (notches, touchpad deltas added up), `audioWidgetLogic.wheelVolume` (grid steps, never above 100 % by the wheel), `workspaceLogic.neighbour` and `HyprlandService.focusNeighbour`; settings `audio.step` (5, 1 to 20) and `workspaces.scroll` (true). Unit: `tst_wheelLogic.qml`, `tst_audioWidgetLogic.qml` (+1), `tst_workspaceLogic.qml` (+1). Nested run with private PipeWire (`--fake-media`) and a virtual pointer's wheel: speaker 100 → 85 → 90 %, microphone 100 → 90 %, workspaces 1 → 3 → 2 → 1 (stops at the first).
- Animations: `components/motion/SmoothNumber.qml`, used by the sound, performance, updates, notifications and Bluetooth numbers (stopped while the widget is not visible). `WidgetHost`: hover backdrop and press shrink for clickable widgets (`clickable`, `hoverBackdrop` contract; sound, media and tray opt out of the backdrop, the dashboard button opts in), grow-in when a widget starts taking space. `IconButton`: highlight fade and an elastic press. Workspaces: press shrink per segment (width and colour were already animated). Bar sections: `move` transitions only while the bar is visible; an `add` transition was tried and dropped (interrupted, it left widgets half faded and small, seen in the nested run). Nested run: the volume number captured mid-roll (100 → 40 → 20 %) and every widget shown at full size after start. Hover and press not captured (the nested window was not on screen); left for the user check.
- Follow-up user request (2026-12-06): the workspace change looked abrupt (each segment resized in 120 ms on its own). The active outline is now one indicator that slides between segments, its leading end first so it stretches and catches up (`workspacesWidgetLogic.js`: `span`, `durations`); segments resize over the same time. Setting `animations.workspaceDuration` (450 ms, 100 to 1500, Settings → Animations), token `workspaceDuration` (0 below the full level). Unit: `tst_workspacesWidgetLogic.qml`, `tst_themeLogic.qml` (+1). Not captured on screen (the nested window was hidden); approved by the user with P5-004.


## P5-004 — Panel and Dashboard Motion

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P5-001

**Description:**

Organic, elastic opening and closing of panels, dashboards, subpanels and dialogs, with content entering in a short stagger.

**Acceptance criteria:**

- [x] Panels open from their bar with an elastic shape; content enters in order; closing is quicker than opening.
- [x] Switching views and subpanels is animated; focus and input work during the animation.
- [x] User check (2026-12-06: animations and adjustable times approved).

**Validation:**

- Nested run with every panel; user check.

**Evidence:**

- `components/motion/Openness.qml` (elastic open in `durationSlow`, close in `durationFast` with `easingExit`, instant below full motion); `assets/shaders/reveal.frag` (+ `.qsb`, checked by `check.sh` `shaders`): a soft edge sweeping from the bar side.
- `PanelHost`: the tab's size follows `Openness` (it grows past its size and settles), the content is revealed from the bar outward, and while open a new content's size and position slide (`shownWidth`, `shownHeight`, `x`, `y`). `SurfaceWindow` (dashboard, Control Center, launcher, power menu, wallpapers, settings, dialogs): fade plus a grow from 96 %, quicker close. `LateralPanel`: the shown view rises a little and is revealed from the top down on opening and on switching views; subpanels already faded and slid. Only visual: the content takes input during the animation.
- Nested run (frames 70 to 80 ms apart, IPC): the clock panel grows to 937 px and settles at 917 px while its calendar appears row by row from the bar; the dashboard grows in and its Control view is revealed from the top down after switching (screenshots reviewed). Full `check.sh`: 73 passed (the new shader included).
- First user check (2026-12-06): slower and more fluid, and the panel should grow out of the bar's hover swelling instead of appearing as a rectangle; a panel near the end of a bar should join the side bar. Redone: the panel is now part of the hole's border (`barLogic.tabOutline`, `holePoints` with a tab), with concave fillets where it meets the bar; it starts as a bump the size of the swelling at the widget and grows in both directions (`panelGeometry`) while the swelling hands over to it; a side closer than 64 px (`PANEL_SNAP`) to the neighbouring bar reaches it and fills the corner (`panelTab`, `snapStart`/`snapEnd`, also when it wraps past the start of the border). Opening 600 ms, closing 220 ms, reveal 600 ms plus the stagger. Unit: `tst_barLogic.qml` (+3: geometry while opening and joined to a bar, tab range per edge, tab in the border, joined on both sides and wrapping). Full `check.sh`: 73 passed. Not captured on screen yet (the nested window was not shown); left for the user check.
- Second user check (2026-12-06): good; a little slower, with the time adjustable. Setting `animations.panelDuration` (default 800 ms, 200 to 2000, Settings → Animations, slider in ms: `SettingField` sliders take `step` and `unit`); tokens `panelDuration` and `panelCloseDuration` (37 %), 0 below the full level, used by `Openness`, the content reveals and the subpanels (which now slide in with an elastic settle and fade in over the same time). Unit: `tst_themeLogic.qml` (+1).
- Third user check (2026-12-06): moving between widget panels (sound, CPU, Bluetooth) slid and resized too fast next to the content's reveal. The tab's slide and resize between panels now take `panelDuration` (InOutCubic), like the reveal, instead of `durationNormal`.


## P5-005 — Launcher, Notifications and Wallpaper Transitions

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P5-001

**Description:**

Animated launcher results, notification cards entering, stacking and leaving, and a transition when the wallpaper and palette change (§8.2 "animate palette transitions").

**Acceptance criteria:**

- [x] Launcher rows and modes animate without slowing typing.
- [x] Notification cards slide in, reflow and leave smoothly.
- [x] Palette changes blend between the old and new colours.
- [x] User check.

**Validation:**

- Nested run; typing latency measured in the launcher; user check.

**Evidence:**

- Launcher (`LauncherView`, `LauncherRow`): rows enter in a stagger (fade and rise) when it opens or changes mode (`fresh` for one entrance time); while typing new rows only brighten in `durationFast` with no delay; the calculator and command views fade in; the box resizes in `durationNormal`.
- Notification cards: a `ListView` keyed by application (`ScriptModel` of app names, newest at the bottom) with `add` (slide in from the bar with an elastic settle), `remove` (slide out, the card keeping its last content) and `displaced` transitions; the frame keeps them shown while one leaves (`leaving`); the height follows smoothly.
- Palette: the existing blend now takes the token `paletteDuration` (900 ms, InOutQuad; 120 ms with reduced motion, being a fade; 0 with animations off). Unit: `tst_themeLogic.qml` (+1). Integration: `theme-service.sh` (reduced motion keeps a short blend, animations off has none).
- Typing latency: a virtual keyboard for the nested compositor was written (scratchpad), but the nested window was not drawing during the measurement; through IPC, the launcher's frames took at most 7 ms (sync plus render, 1.7 ms average). Left for the user check, with the cards and the palette.
- First user check (2026-12-06): choosing a wallpaper scrolled the carousel back to the start and played awww's transition before the colours changed. Now, since the preview already shows the image full size: the toolbar, carousel, palette row and dimming fade away at once and the image stays still; the cards are frozen while applying (`cards`, not rebuilt by a rescan); awww sets it without a transition (`WallpaperService.applyNow`; `apply` keeps the transition for the other callers) and the panel closes when awww shows it, while the colours blend. A failure brings the selector back with the error. Full `check.sh`: 73 passed.
- User request (2026-12-06): make the Wallust palettes whenever an image is added to the wallpaper folder. `WallpaperService` watches the root folder with Qt's `FolderListModel` (file system watcher, no polling, no new dependency) and scans again `WATCH_DELAY_MS` (3 s) after its images change, also once at start; the thumbnails and palettes of new images are then made in the background as before, without opening the selector. Subfolders are not watched (their images are found at the next scan). Unit: `tst_wallpaperLogic.qml` (+1). Integration: `wallpaper-service.sh` "watched folder" (a new image found with its thumbnail and palette without a refresh; a removed one dropped).
- Second user check (2026-12-06): the bars reappeared already in the new colours, abruptly. `ThemeService.holdColors()`/`releaseColors()` (IPC `theme hold`, `release`; released by itself after 5 s): while held a new palette is taken but the colours on screen stay; the wallpaper selector holds them when applying and releases them once it has gone (destroyed after its closing fade), so the bars come back as they were and then blend over `paletteDuration`. Integration: `theme-service.sh` (held colours unchanged, blend after release).
- Third user check (2026-12-07): the bars still came back abruptly, old colours first and then a quick change. Now (`ThemeService.revealPalette()`, IPC `theme reveal`/`revealStage`, stages away → entering → swapping → sweeping): the selector sends the bars away when it applies; once it has gone each bar slides back in from its side with the old colours (`revealDuration` 1100 ms, OutQuint, `revealStagger` 120 ms between bars, `BarEdgeState.away`/`delay`); then `BarFrame` takes a still picture of the old colours and the new ones are wiped in over `paletteDuration` through two masked layers (`MultiEffect`): top and bottom bars from their ends to the middle, left bar top down, right bar bottom up. With reduced motion or animations off, the colours only blend as before. The selector itself goes at once after applying (`closeStill`, `SurfaceWindow`): its shrinking fade over the real wallpaper showed a jump. A corner-to-middle growth was tried and dropped at the user's choice. Unit: `tst_themeLogic.qml` (+1). Integration: `theme-service.sh` (reveal stages, old colours while entering, new colours at once when sweeping, nothing with reduced motion). User: "lo dejaremos así de momento".

## P5-006 — Power Menu Widget

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P5-001

**Description:**

A power button for the bars (top left by default, §9.1) that opens the power menu.

**Acceptance criteria:**

- [x] Registered widget type for both orientations; opens the existing power menu.
- [x] In the default layout; layouts already saved are not changed.

**Validation:**

- Unit test of the registry entry; nested run; user check.

**Evidence:**

- `modules/bar/widgets/PowerButton.qml` (type `power`, both orientations, no settings): the `power` icon; a click toggles the `power-menu` overlay on its monitor, highlighted while open. First in the top bar's start section of `config/defaults.json`; a saved `bars` layout replaces the default list as a whole, so it is not changed. Unit: `tst_widgetRegistry.qml` (`test_powerButton`). Integration: `settings-service.sh` and `edit-mode.sh` expectations follow the new default layout. Full `check.sh`: 75 passed.
- User check (2026-12-07): accepted in the nested session ("esta bien te lo valido").

## P5-007 — Weather Widget

- **Status:** COMPLETED
- **Priority:** LOW
- **Dependencies:** P5-001

**Description:**

The current conditions icon and temperature in a bar; hovering opens the weather card.

**Acceptance criteria:**

- [x] Uses `WeatherService` only; shows stale and unavailable states.
- [x] Options: temperature shown, units from the weather settings.

**Validation:**

- Nested run with `--fake-weather`; user check.

**Evidence:**

- `modules/bar/widgets/Weather.qml` (type `weather`, setting `temperature`): the condition icon and temperature; dimmed when the data is old or missing (unknown icon); its panel is the clock's `WeatherCard`. User request (2026-12-07): the weather as a widget of its own; the clock gets a `weather` setting (default true) to keep or drop the card in its panel. Unit: `tst_barSettingsLogic.qml` (clock options).
- User feedback (2026-12-07, later): the clock's `weather` option becomes the global setting `weather.withClock` (Settings → Weather, "Join to the clock", default off), like the timer: `WeatherBadge` (icon and temperature, shared with the widget) before the hour and the card in the clock's panel.
- User check (2026-12-07): weather widget and weather joined to the clock (before the hour, then the timer) accepted in the nested session with `--fake-weather`.

## P5-008 — Quick Utility Widgets

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P5-001

**Description:**

Small buttons for the bars: screenshot, clipboard history, Do Not Disturb, keep the screen on (idle inhibition) and keyboard layout (shows the current one; a click switches).

**Acceptance criteria:**

- [x] Each one a widget type with its own options, through services (`ScreenshotService`, `ClipboardService`, `DoNotDisturbService`, a new idle-inhibit service, `HyprlandService` for layouts).
- [x] Hidden when its tool is missing; states shown by shape, not only colour.

**Validation:**

- Unit and headless integration tests of the new services; nested run; user check.

**Evidence:**

- Widget types (shared body `UtilityButton.qml`: icon, optional text and state badge, left and right click; `shown: false` takes no space):
  - `screenshot` (`Screenshot.qml`, settings `fullScreen`, `delay` 0-10 s): a click captures a region or the whole screen, a right click opens the folder; hidden without flameshot.
  - `clipboard` (`ClipboardButton.qml`): a click opens the launcher on the history (`PanelService.openLauncher("v ")`, which the launcher's IPC `open` now also uses), a right click pauses or resumes recording, with a pause badge while paused; hidden without cliphist.
  - `dnd` (`DoNotDisturb.qml`): a click turns Do Not Disturb on or off; bell or crossed-out bell.
  - `keep-awake` (`KeepAwake.qml`): a click toggles `IdleInhibitService`; a cup with or without steam (new icons `coffee`, `coffee-off`); hidden without Wayland.
  - `keyboard-layout` (`KeyboardLayout.qml`, setting `icon`): the active layout's code; a click switches to the next; hidden with one layout.
- `services/session/IdleInhibitService.qml`: Quickshell's Wayland `IdleInhibitor` on a transparent 1×1 background layer window (`IdleInhibitSurface.qml`, in its own file because PanelWindow does not compile headless), created only while on; IPC `idleInhibit` (status, set on/off, toggle). No idle daemon runs in the user's session today (no hypridle), so it has no visible effect there yet.
- `services/hyprland/KeyboardLayoutService.qml`, `keyboardLogic.js`: layouts of the main keyboard from `hyprctl -j devices`, read at start and on Hyprland's `activelayout` and `configreloaded` events; `hyprctl switchxkblayout all next`; IPC `keyboard` (status, next, refresh).
- Unit: `tst_keyboardLogic.qml`, `tst_widgetRegistry.qml` (`test_utilityWidgets`). Integration: `utility-services.sh` (fake hyprctl: layouts, switch, one layout, unusable answer; idle inhibit refused without Wayland).
- Nested run (2026-12-07, layouts `es,us` set in the nested Hyprland): the five widgets added to the top bar; `keyboard next` switched every keyboard to English (US) and back; `idleInhibit set on` created the 1×1 layer `mao-shell-idle-inhibit` (holding true) and `off` removed it. No warnings in the log.
- User request (2026-12-07): panels for the clipboard and screenshot widgets. `ClipboardCard.qml`: the last 8 items (read when it opens), choosing one copies it again and closes the panel; "Show all" (launcher on the history), pause or resume (only when mao-shell records) and clear (confirmation). The clipboard widget's click now pins this panel (hovering shows it). `ScreenshotCard.qml`: region or whole screen, a wait of 0, 3, 5 or 10 s (starting at the widget's `delay`), the `screenshot.copy` switch and the folder; the panel closes before the capture. The screenshot widget's click still captures at once, a right click pins the panel. Nested: both panels opened through IPC with four sample items in the session's temporary cliphist database, no warnings.
- User check (2026-12-07): accepted in the nested session ("me mola bastante, podemos proseguir").

## P5-009 — Open Applications Widget

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P5-001

**Description:**

An icon for each running program, for either orientation: a click focuses it (or its next window), the active one is marked, hovering shows its windows (user decision 2026-12-06).

**Acceptance criteria:**

- [x] From the open window list (Quickshell toplevels or Hyprland clients), grouped by application, with icons from desktop entries.
- [x] Options: this monitor only or all, group or not; middle click closes after a confirmation only when configured.
- [x] Windows opening and closing are animated.

**Validation:**

- Unit tests of grouping; nested run with several windows; user check.

**Evidence:**

- `services/applications/WindowService.qml`, `windowLogic.js`: windows from Quickshell's Wayland toplevel management (event-driven), with ids of mao-shell's own; grouping by application in order of appearance, per monitor or all, grouped or one per window; the next window of a group. Focusing goes through `HyprlandService.focusToplevel` (dispatch to the window's address, `workspaceLogic.focusWindowDispatch`), because Hyprland ignores activation requests by default (`misc:focus_on_activate` false); the toplevel's own `activate()` is the fallback. IPC `windows` (list, activate). `ApplicationService.applicationName`.
- `modules/bar/widgets/OpenApps.qml` (type `open-apps`, settings `thisMonitor` true, `grouped` true, `middleClose` false): icons from desktop entries (generic icon without one); focused: a long mark, others: a dot per window up to three; click focuses (next window when focused), hover shows `OpenAppsCard.qml` (the windows of the icon under the pointer, the focused one checked, choosing one focuses it), right click pins it, middle click asks `PanelService.confirm` and closes the application's windows only with `middleClose`. Icons grow in and shrink out (`ListView` add/remove/displaced transitions on a `ScriptModel` of keys), only with full motion. No windows: no space.
- Unit: `tst_windowLogic.qml`, `tst_workspaceLogic.qml` (`test_focusWindowDispatch`).
- Nested run (2026-12-07): two kitty windows listed with titles and focus; `windows activate 1` focused the first (Hyprland's active window followed); the panel opened; ungrouped option applied; closing a window removed it from the list. No warnings in the log.
- User check (2026-12-07): accepted in the nested session ("esta bien me parece correcto").
- User request (2026-12-07, after closing): the options in Settings, not in Bars. Settings → Open applications (`openApps.thisMonitor`, `grouped`, `middleClose`), shared by every `open-apps` widget, which has no options now.

## P5-010 — Quick Application Menu Widget

- **Status:** COMPLETED
- **Priority:** LOW
- **Dependencies:** P5-001

**Description:**

A button that opens a small menu of chosen applications (favourites) to launch quickly (user decision 2026-12-06).

**Acceptance criteria:**

- [x] Favourites chosen in Settings (Favourite applications) from the installed applications; launched through `ApplicationService`.
- [x] Keyboard use; missing applications left out.

**Validation:**

- Unit tests; nested run; user check.

**Evidence:**

- `modules/bar/widgets/AppMenu.qml` (type `app-menu`, setting `apps`: desktop entry ids, up to 12; new icon `apps`): hovering shows `AppMenuCard.qml`, a click pins it. The card lists the chosen applications that are installed (others left out) with icon and name; click, Enter or Space launches through `ApplicationService.launch` and closes the panel; Up/Down or Tab move, and pinned, the first one takes the keyboard. Without favourites it offers to open Settings → Bars.
- Widget options of a new kind `apps` (`barSettingsLogic.optionsOf` for list defaults; checked: strings, no duplicates, at most the limit; the empty default removes the setting) and `modules/settings/AppPicker.qml` in Settings → Bars: the chosen ones with move up and remove (not installed ones dimmed), and a search of installed applications to add more. `UtilityButton.takesClicks` leaves clicks to WidgetHost.
- Unit: `tst_barSettingsLogic.qml` (`test_appsOption`).
- Nested run (2026-12-07): favourites `kitty`, `firefox` and a missing id saved through `settings editWidget`; a duplicate refused; the panel and Settings → Bars opened without warnings.
- User request (2026-12-07): see the favourites' icons. New setting `icons` (default true): the bar shows each installed favourite's icon (generic icon without one); a click launches it, a right click pins the panel, hovering shows it. With icons off or no favourites, the single button as before. Nested: favourites kitty and firefox set, panel opened, no warnings.
- User request (2026-12-07): the favourites in a Settings section of their own, Bars only for which widgets each bar has. Settings → Favourite applications (`favorites.apps`, kind `favorites`: installed applications searched and added, moved up or down and removed, up to 12, validated in `settingsLogic.validate`; `favorites.icons`), shared by every `app-menu` widget, which has no options now. The widget option kind `apps` and its editor in Bars were removed. The panel's button opens that section. Unit: `tst_settingsLogic.qml` (`test_favorites`). Nested: favourites set through `settings set`, the section and the panel opened without warnings.
- User decision (2026-12-07): no widget options in Settings → Bars. New section Settings → Widgets (`WidgetOptions.qml`, field kind `widgetOptions`): a card per placed widget with options, under its name and bar, saved per widget through `editWidget` `option`; the width options edit mode resizes are left out (edit mode only, user choice); edit mode's settings action opens it. `barSettingsLogic.entries` gives each row's `size`. Unit: `tst_barSettingsLogic.qml`, `tst_settingsLogic.qml` (catalogue).
- User decision (2026-12-07, later): instead of a Widgets section, each widget type with options has a Settings section (Clock, Workspaces, Performance, Sound, Network, Bluetooth, Keyboard; the weather and screenshot widgets' options in Weather and Screenshots), shared by every widget of the type (registry `shared`, WidgetHost merges it into `settings`); the Widgets section and `WidgetOptions.qml` were removed. Configuration format version 2 with migration `widgetRegistry.liftOptions` (backup `.v1.bak`). Edit mode's settings action opens the widget's section. Unit: `tst_widgetRegistry.qml` (`test_sharedGroups`, `test_liftOptions`), `tst_settingsLogic.qml` (`test_widgetSections`). Integration: `config-service.sh` (migration 1 → 2 and backup), `settings-service.sh` (a shared option is refused per widget and set in its section).
- User check (2026-12-07): accepted ("está de ptm de momento"); anything odd will be reported in daily use.

## P5-011 — Audio Visualizer in the Bottom Bar

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P5-002

**Description:**

CAVA-style bars on both sides of the media player, drawn as part of the bottom bar's own shape (§12, user decision 2026-12-06).

**Acceptance criteria:**

- [x] Audio from the system output through one capture (cava in raw mode, unless Quickshell's PipeWire gives the data), started only while shown and sound plays.
- [x] Wallust colours; options for style, sensitivity, height and intensity; can be off without hiding the bar.
- [x] CPU cost measured and acceptable.
- [x] User check (2026-12-08).

**Validation:**

- Unit tests of the data parsing; nested run with music; CPU measured; user check.

**Evidence:**

- User request (2026-12-07): a wave style ("estilo ondas"), the media widget in the middle of the bottom bar (already the default layout) and the sides chosen: left, right or both.
- `services/audio/VisualizerService.qml`, `visualizerLogic.js`, `VisualizerConsumer.qml`: one `cava` (PipeWire input, mono, raw ASCII, 24 bars, 30 fps; its configuration written to `$XDG_RUNTIME_DIR/mao-shell/cava.conf`), running only while `visualizer.enabled`, full motion, a bottom bar showing it and an MPRIS player playing; started again only when its sensitivity or smoothing change. IPC `visualizer status`.
- `modules/bar/waveLogic.js`, `assets/shaders/wave.frag`: regions beside the media widget (or the middle without one), lowest frequencies next to the player, faded at both ends; drawn on the GPU as a rise of the bottom border in the frame's colour with the palette's accent over it. A first version rebuilt the frame's shape for each frame of sound: quickshell used 43 % (then 29 % as a shape of its own); with the shader 2 % (cava about 2 %), measured over 10 s in the nested session with music playing.
- Settings → Sound wave: on/off, sides (both, left, right), height (4-60 px), sensitivity (10-300 %), smoothing (0-100). Reduced motion or animations off: no wave, cava stopped.
- Unit: `tst_visualizerLogic.qml`, `tst_waveLogic.qml`, `tst_settingsLogic.qml` (catalogue).
- Nested run (2026-12-07): with the user's own music playing, `visualizer status` showed cava running with changing peaks; no warnings. The look is left for the user check.
- Fixed (2026-12-08): the wave never drew because `wave.frag`'s GLSL ES 100 build failed on this machine's OpenGL ES driver (NVIDIA: integer `clamp` and int/float mixing), logged as "Failed to build graphics pipeline state" on every frame. The shader now uses only float arithmetic. The offscreen test proved nothing: offscreen, Qt draws no ShaderEffect at all, not even a plain red one.
- Redesign (user, 2026-12-08, after trying several looks): the wave is drawn on its own layer surface under the windows (`waveWindow`, layer Bottom, the frame's namespace for the same blur, no input), so it never covers a window; while sound plays the bottom bar gets thinner beside the player (`visualizer.lower`, 0-90 % of its thickness, default 60; the hole's border is cut down by `waveLogic.dip`, animated) and the wave starts from there, back to the border at the regions' ends. Styles: `wave` (default; a smooth curve through the spectrum, mirrored on both sides of the player, after Cavasik's wave mode, own code), `ripple` (the border as a sound line going up and down, waves travelling away from the player from a 32-value loudness history, smooth between cava frames with a FrameAnimation) and `bars` (rounded bars). The fill blends from the frame's colour to the palette's accent toward the top (`visualizer.gradient`); "Lift quiet sound" (`visualizer.boost`) normalises by a running peak; height default 32 px. No hover bulge on the bottom bar while the wave shows (its shape showed through).
- Fixed (2026-12-08): changing sensitivity or smoothing stopped cava for good (it was started again before the old process had exited); now it starts again from `onExited`. Checked in the nested run with four quick changes through IPC.
- Nested run (2026-12-08) with the user's own sound: every style drawn, a test window (kitty in the nested session) covers the wave, captured with grim on the nested output only. CPU over 8 s, nested session with music: quickshell 11-15 % with the wave off, 15-22 % on (about 4-7 points for the wave), cava about 2.5 %.
- Unit: `tst_visualizerLogic.qml` (+gain), `tst_waveLogic.qml` (+dip, phase, dipShare). Full `check.sh`: 78 passed.

## P5-012 — Design Pass by Section

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P5-001 to P5-005

**Description:**

One section at a time, the visual changes the user asks for (design notes above), starting with the wallpaper selector. Sub-tasks are added here as each section is discussed.

**Sub-tasks:**

- [x] Sound wave colours follow the new wallpaper's sweep instead of jumping (user check 2026-12-09; some clipping seen only in the nested session).
- [x] Bar icons in a colour from the palette, Settings → Icons → bar icon colour (accent by default; user check 2026-12-09).
- [x] Top bar reviewed: fine as it is (user, 2026-12-09).
- [x] Bottom bar, media widget, panel and sound wave reviewed: fine (user, 2026-12-09).
- [x] Right bar reviewed: the tray stays as it is; hovering the bell opens the notification panel without marking anything read, a click pins it and marks everything read (user check 2026-12-10).
- [x] General Dashboard discussed (2026-12-10): redesign planned as P5-024.
- [x] Widget panels reviewed side by side (`tests/visual/PanelsPreview.qml`, nested run with every fake): fine as they are (user, 2026-12-15).
- [x] Control Center discussed (2026-12-15): redesign planned as P5-026.
- [x] Settings window. Redesign (user 2026-12-15, "dale caña" to all five): switches filled with `primary` when on; choices as `SegmentedChoice` (a list only when they do not fit); sections in groups (General, Desktop, Widgets) with distinct icons (new star, layout, shapes, command, sparkles) and a wider list; a header with the icon in an accent bubble and the group; every field a card with short controls on the right; content centred, up to 64 text sizes wide. Unit test of groups and icons; nested captures (sound wave, notifications, bars); full `check.sh` 81 passed. Tiles fitted to their room afterwards (a57181f, 670d469). User went on to P5-013 after seeing it (2026-12-15). Then (user ok 2026-12-15): fields grouped in titled blocks, one card per block with thin lines between fields (`settingsLogic.blocks`, unit test; 0aaa76b); full `check.sh` 81 passed.
- [x] Settings window and sliders (user, 2026-12-14): the section list scrolls (Flickable, keyboard keeps the row in view); every Slider and Dial takes the mouse wheel (RangeInput `onWheel`, `rangeLogic.wheelNotches` with unit tests, `wheelOnHover` to require focus instead). Full `check.sh`: 81 passed. User check 2026-12-15 in a nested run (`--temp-config --fake-media`): the page scrolls with the pointer over its fields, sliders and dials take the wheel, the section list scrolls; ok.
- [x] Open applications widget (user, 2026-12-14): bar icons larger (22 px in a 30 px cell, which fits the side bars); its panel shows the application's logo large (≈44 px) beside its name, over the windows. Nested run with kitty, Dolphin and pavucontrol; user ok. Full `check.sh`: 81 passed.
- [x] Bottom bar wave and open applications size (user, 2026-12-14): the wave and the lowered border run only up to the nearest other bottom widget on each side of the player (`waveLogic.bounds`, unit tests) and up to a panel open on the bottom bar (the player's panel still widens its gap); `openApps.iconSize` (40-100 %, default 70) of the bar's thickness, widgets get their bar's `edge` from WidgetHost. Full `check.sh`: 81 passed. Nested run with Spotify and widgets on the bottom and top bars; user ok.
- [x] Launcher and power menu (user request 2026-12-14; user ok, launcher blur off by default, redesign in P5-025): the whole screen behind them blurred (new layer namespace `mao-shell-scrim`, layer rule in the nested config and proposed in docs/HYPRLAND_INTEGRATION.md; the wallpaper selector keeps `mao-shell-overlay`) and darkened; nested runs copy the session's blur size and passes; power menu buttons a tenth of the screen's width, larger icons and text; launcher text 115 % and icons 125 %. Settings → Launcher (`launcher.textScale`, `iconScale`, `blur` off by default per user 2026-12-14, `dim`) and Settings → Power menu (`powerMenu.size`, `blur`, `dim`). Nested captures of both, also at 160 % without blur; full `check.sh` 81 passed. Tiles fitted to their room afterwards (a57181f, 670d469). User went on to P5-013 after seeing it (2026-12-15).
- [x] One speed for everything that unfolds (user, 2026-12-10): Settings → Animations' panel duration now also times content reveals (no extra stagger), the dashboard's subpanels (room 60 %, card 40 % of it) and notification cards sliding in (out: the closing share); the setting's label and description say so. Full `check.sh`: 79 passed.
- [x] Fix: a pinned panel moving to a widget on another bar grew from the old panel's place; it now grows out of the new widget (`Openness.regrow()`; user check 2026-12-09).
- [x] Wallpaper selector: tried on 2026-12-09 a header with the full name, size and place, a wider toolbar, one box and a band across the carousel; the user kept the original design.

**Acceptance criteria:**

- [x] Every section has had its pass, with the user's check (ROADMAP Phase 5 criterion).

**Validation:**

- Screenshots before and after; user check per section.

**Evidence:**

- Wave: `wave.frag` gets the old colours, the sweep's progress and its position (`oldColor`, `oldAccent`, `wipe`, `originX`, `screenWidth`); `BarFrame` takes the old colours at the reveal's "swapping" stage. Icons: tone `bar` (`iconLogic.js`) → `ThemeService.barIcon` from `icons.barColor`; `IconButton.iconTone`; bar widgets use it. `check.sh --only qmllint,unit,shaders`: passed (554 unit tests).

## P5-013 — Visual Profiles and Surface Materials

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P5-012

**Description:**

Minimal, Glass, Balanced and Compact profiles and a custom one, with transparency and blur per bar and panel (§8.4, §34.7).

User decisions (2026-12-15): one transparency for the bars and the panels that grow out of them (they are one shape; §8.4's "independent settings" for bars and extended panels is satisfied by the launcher's and power menu's own blur and the dashboard cards); blur off by moving the frame to a layer namespace without a rule (the bars are drawn again once; the user's Hyprland configuration is not touched); profiles: Minimal (opaque, no blur, transparent cards, reduced motion), Glass (60 %, blur, transparent cards), Balanced (today's look: 88 %, blur, filled cards), Compact (Balanced, denser spacing and thinner bars, quicker animations), Custom (the user's values, kept while another profile is chosen; changing any detail switches to Custom). Section Settings → Appearance.

**Steps:**

1. `appearanceLogic.js` (pure, unit tests): profiles, effective values, customizing a detail; `appearance` in the defaults; configuration version 4 moves `dashboard.background` into it.
2. ThemeService applies the effective values: surface opacity, blur, density (spacing, bar thickness), motion (reduced, quick), cards; the dashboard and its toolbar button use them. Accessibility (reduced motion, high contrast) still wins.
3. Frame blur on/off through its layer namespace.
4. Settings → Appearance: the profile and each detail.
5. Captures of each profile; documentation; user check.

**Acceptance criteria:**

- [x] A profile sets materials, density and motion together; the custom one keeps the user's choices.
- [x] Applied live and consistent across components.

**Validation:**

- Unit tests; screenshots of each profile; user check.

**Evidence:**

- Steps 1-4 (2026-12-15): `appearanceLogic.js` (profiles, `effective`, `customize`, `choose`, migration 3 → 4) with `tst_appearanceLogic.qml` (profiles, custom kept, tokens: Glass 0.6, Minimal opaque without blur and reduced, Compact denser and quicker, high contrast and animations off win); `config-service.sh` section "migration 3 -> 4" (transparent background read as Custom, `.v3.bak`); ThemeService `profile`, `appearance`, `cards`; dashboard cards and its toolbar button go through the profile; Settings → Appearance (profile as segments, opacity slider, blur, cards, density, motion). Blur: the frame moves to `mao-shell-plain` and is made again (checked in a nested run: `hyprctl layers` shows `mao-shell-plain` with blur off and `mao-shell-frame` again with it on; a live namespace change alone did not apply). Nested captures of the dashboard with each profile (cards, density and thinner bars visible; the nested desktop has no wallpaper, so transparency is not visible there) and of Settings → Appearance. Fixed on the way: a segmented choice moved beside a field's name spilled out of its card (now two fixed copies). User check (2026-12-15): transparency and blur ok in the nested session with a wallpaper (the user's session still runs Waybar, so the nested one is where mao-shell runs).

## P5-014 — Palettes: Wallust Variants and Custom Palettes

- **Status:** COMPLETED
- **Priority:** LOW
- **Dependencies:** P5-013

**Description:**

User decision (2026-12-17): Wallust keeps defining the colours. mao-shell asks Wallust for named variants of the current wallpaper's palette, and the user can also make palettes of their own (§8.3).

Wallust variants (same image, Wallust's `--palette` mode, the user's other Wallust settings kept): Normal (the user's own mode, today `dark16`), Complementary (`darkcomp16`), Intense (`harddark16`), Soft (`softdark16`), Sober (`saliencedarkbalanced16`), Light (`light16`). Made in the background with the user's settings and without their templates, as the wallpaper palettes are (§20.5).

User decision (2026-12-17, later): by default Wallust's own palette is applied (Normal); the user chooses which variant is applied automatically whenever the wallpaper changes (one setting for every wallpaper, no per-wallpaper choice). Assumptions (to confirm at the check): a custom palette starts as a copy of a Wallust variant, and the user names it; choosing any palette applies it through `wallust cs`, so the user's Wallust templates (Hyprland, rofi, Waybar, SDDM) follow, as when the wallpaper changes; "Automatic" goes back to the user's Wallust settings as they are.

**Steps:**

1. Variants (user decision, 2026-12-17: made little by little for every image of the folder and kept, never made twice): after the wallpaper palettes, WallpaperService makes the five other variants of each image (Normal is its palette), one image at a time at `nice 19`, the current wallpaper's first, kept in `<wallpaper cache>/variants` as `<key>.<variant>.json` and `.wallust` and deleted with the image; `services/wallpaper/PaletteService.qml` reads the current wallpaper's; unit tests; integration test with the fake Wallust.
2. Choice: `palette.style` (the variant applied automatically when the wallpaper changes, "" = the user's Wallust mode, default); applying a wallpaper uses it, and the wallpaper palettes made ahead of time follow it; choosing applies through `wallust cs`; preview without applying (ThemeService shows it, cancel returns).
3. ~~Custom palettes~~ (removed, user decision 2026-12-18: not useful; made in 616e075, taken out again).
4. Settings → Appearance → Colours: variant cards with swatches, preview on hover or focus, apply. Also (user request 2026-12-18) a palettes widget: a bar button with a panel and a dashboard tile, both with the same cards.
5. Docs (COMPONENT_SPECS §8.3, DESIGN_PATTERNS theme, CHANGELOG), nested check with private Wallust; user check.

**Acceptance criteria:**

- [x] The Wallust variants of the current wallpaper are listed by name and applied with Wallust.
- ~~Custom palettes~~ (removed by the user, 2026-12-18).
- [x] The palettes widget in the bar (with its panel) and on the dashboard.
- [x] Preview without applying; Normal returns to Wallust's own colours.
- [x] Development runs never touch the user's Wallust output (private Wallust, as in P4-018; `MAO_SHELL_WALLUST_DIR`).

**Validation:**

- Unit and headless integration tests; nested captures; user check.

**Evidence:**

- Step 1 (2026-12-17): `PALETTE_SCRIPT` takes triples (image, name, Wallust mode); `VARIANTS`, `variantArgs`, `parseVariants`, `VARIANT_READ_SCRIPT` in `wallpaperLogic.js`; `PaletteService` makes the six variants of the current wallpaper at `nice 19` in `<wallpaper cache>/variants`, keeps only the current wallpaper's, retries a failed one once per run; IPC `palettes status`. Unit test `test_variants`; `wallpaper-service.sh` section "variants" (six modes asked, files private, other wallpaper's deleted, six runs per new wallpaper). Real Wallust 3.5.2 on one of the user's wallpapers (output in the scratchpad, user's config read only): six distinct palettes (e.g. color4 #92545A normal, #3B928A complementary; background #FFFFFE light). Full `check.sh` 81 passed.
- Step 1 reworked (2026-12-17, user: compute them for every wallpaper little by little and keep them): the variants of every image are made after the palettes and kept until the image goes (scan lists `variants/` as names, `staleFiles` and `PRUNE_SCRIPT` remove them with the image); the current wallpaper's go first (`prioritize`); `PaletteService` only reads them. Unit test `test_variants` (missing variants, split batch, scan, stale files); `wallpaper-service.sh`: 15 variants for 3 images, five Wallust runs per changed image, leftovers deleted, no Wallust run when switching between wallpapers already done. Full `check.sh` 81 passed.
- Step 2 (2026-12-18): `palette.style` in the defaults ("" = the user's Wallust mode; `styleOf` turns "normal" and unknown values into ""). Applying a wallpaper with a style: the theme takes the variant's kept palette while awww works (read beside it), then `WALLUST_APPLY_SCRIPT` applies `variants/<key>.<variant>.wallust` with `wallust cs` (`wallust run -p <mode>` while it is not made); with a palette script, the script runs first and the variant after it, the variant pinned on screen meanwhile (`ThemeService.pinPalette`) so the user's palette does not flash. `PaletteService.choose(id)` saves the style and applies it to the current wallpaper without awww (`WallpaperService.applyStyle`; Normal runs the user's script again); `preview(id)` / `cancelPreview()` through `ThemeService.previewPalette` / `endPreview`, nothing applied. IPC `palettes choose|preview|cancel`, `style` in `palettes status` and `wallpaper status`. Unit test `test_style`; `wallpaper-service.sh` section "palette style" (preview and cancel, choose soft applied with `cs` and saved, script not run, a wallpaper change keeps the style with the variant on screen during the script, Normal back); fake Wallust's toml copy written atomically (a race with the variants). Full `check.sh` 81 passed. Not yet tried with the real Wallust in the nested session.
- Step 3 (2026-12-18; user confirmed both assumptions: a custom palette starts as a copy and is applied with `wallust cs`): `services/wallpaper/paletteLogic.js` (ids `custom-<n>`, names up to 40 characters, at most 50 palettes, `customList`, `styleOf` with custom ids, `create`, `rename`, `remove`, `edit` with the contrast check: text on the background 4.5, the accent on the background 3, `pywalJson`). `palette.custom` in the defaults. `PaletteService` `create(source, name)` (from a variant or a custom palette), `rename`, `remove` (the chosen one goes back to Normal), `edit` (refused with the problems when the contrast is too low; the chosen one applied again); `choose` and `preview` take custom ids. A chosen custom palette is written as `<wallpaper cache>/custom/<id>.json` (pywal format, private) and applied with `wallust cs -f pywal`, checked with the real Wallust 3.5.2 in a scratch configuration (template written with the exact colours); it stays when the wallpaper changes (after the palette script, pinned meanwhile). IPC `palettes customs|create|rename|remove|edit`. Unit test `tst_paletteLogic`; `wallpaper-service.sh` section "custom palettes". Full `check.sh` 81 passed.
- Nested check (2026-12-18, real Wallust 3.5.2, six of the user's wallpapers): nested sessions apply palettes with their own Wallust configuration (`MAO_SHELL_WALLUST_DIR`, `withWallustDir`; before, `wallust cs` would have used the user's templates). Fixed on the way: images whose palette was being made when the queue was built never got variants (10 of 30 made); a style chosen while a wallpaper was still being applied was saved but not applied (now applied when it ends). Checked: Complementary applied (theme and the private palette file agree), a wallpaper change keeps it without showing the normal palette, a custom palette created, edited and applied (`custom/custom-1.json` private); the user's Wallust outputs (mao-shell palette, Hyprland, rofi, Waybar, SDDM) unchanged. Full `check.sh` 81 passed. Waiting for the user's check by IPC (the Settings page is step 4).
- Step 4 (2026-12-18, user: the palettes belong in Settings): Settings → Appearance → block "Colours", field kind "palettes" (`palette.style`, read only for SettingsService; PaletteService saves) shown by `modules/settings/PalettePicker.qml`: cards with each palette's background, eight of its colours and its name in its text colour (Wallust variants of the current wallpaper, then the user's own), the chosen one outlined; pointing at a card or focusing it previews it, click/Enter/Space chooses it; "Save as my own" with a name; for the user's own, rename, delete and a colour editor (18 fields #RRGGBB with swatches, contrast problems explained). Texts in English and Spanish. qmllint, unit, settings and translation tests passed; full `check.sh` 81 passed. Loaded in the nested session without errors (no capture: the nested window was not on screen). Waiting for the user's check.
- 2026-12-18 (user check: "es perfecto"; custom palettes not useful, wanted as a widget too): custom palettes removed (`paletteLogic.js`, `palette.custom`, PaletteService create/rename/remove/edit and their IPC, editor, tests, texts). The cards are `modules/bar/widgets/PaletteCards.qml` (columns, card height, names), used by `modules/settings/PalettePicker.qml`, the bar widget `palettes` (`Palettes.qml`, new icon `palette`, panel `PalettesCard.qml`) and the dashboard tile `palettes` (`PalettesTile.qml`, 2×1 without names, 4×1, 2×2). Full `check.sh` 81 passed; nested session with the widget in the top bar and the tile on the General page, no errors in the log. Waiting for the user's check.
- Step 5 and close (2026-12-18): user check in the nested session ("está increíble lo de las paletas"). Docs: COMPONENT_SPECS §8.3 (variants, cards in three places, custom palettes removed), §34.7 and acceptance item 31; DESIGN_PATTERNS wallpaper entry (variants, style, preview, pin, `MAO_SHELL_WALLUST_DIR`); CHANGELOG. P5-014 COMPLETED.

## P5-015 — Typography, Density and Accessibility

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P5-013

**Description:**

Typographic hierarchy, monospaced numerals, density modes, independent text and UI scaling, high contrast (§8.6, §8.8, §34.8).

User decisions (2026-12-15): two sliders in Settings → Appearance, block "Size", not changed by the profiles: text size (letters only) and interface scale (everything: text, icons, spacing, radii, bars, panels), like a desktop zoom; the Settings content grows with them, so on a large screen raising the scale fills more of it.

**Steps:**

1. `accessibility.textScale` and `accessibility.uiScale` (75-200 %) in the defaults and the Settings catalogue; `buildTokens` scales the tokens (unit tests); icons follow the interface scale, not the text size.
2. Fixed pixel sizes in components and modules go through the interface scale.
3. Nested captures at 75, 100, 150 and 200 %; user check.
4. Rest of the task (typographic hierarchy, monospaced numerals, high contrast review). High contrast reviewed by the user in the nested session (2026-12-16); monospaced numerals already in the changing values (clock, percentages, counters, temperatures, timer), the weather tile's maximum and minimum left.
   User decisions (2026-12-16): three levels, heading (a new `display` size, about 28 px, semibold), body (13 px, regular) and notes (small, muted), applied the same way to the Settings section header, the dashboard greeting and panel titles.
5. Fonts (user request, 2026-12-16): Settings → Appearance, block "Fonts", chooses the interface, headings and numbers fonts among the installed families (searchable list, each name drawn in its font, "System default" first). Saved as `fonts.interface`, `fonts.headings`, `fonts.numbers` ("" = system default); applied at once through the theme tokens.

**Acceptance criteria:**

- [x] Every surface usable at the supported scales and densities, and in high contrast.

**Validation:**

- Screenshots at each level; user check.

**Evidence:**

- Steps 1-3 (2026-12-15): `accessibility.uiScale` and `textScale` (defaults 100, Settings → Appearance → Size, sliders 75-200 %); `buildTokens` scales spacing, radii, focus ring, bar thickness and `iconSize` by the interface scale and text sizes by both (`tst_themeLogic` `test_scales`: values, clamping, density combined); `Icon` uses `iconSize`; about 45 fixed pixel sizes in components and modules go through `ThemeService.uiScale`. Fixed on the way: a slider beside a field's name kept the y the column gave it and dropped below its row. Nested captures on a 1920×1080 virtual output: Settings at 100 %, interface 150 %, text 150 %; dashboard and launcher at 75 % and 200 %. Full `check.sh` 81 passed. Known limit: at 200 % on a 1920 px screen the top bar runs out of room and the workspaces overlap the metrics. After the user's check (2026-12-15: the slider changed too much and too abruptly) the two scales are chosen among 75, 100, 120 and 140 % as segments (a number field with `presets`); nested capture of Settings → Appearance with 120 % chosen. Step 4 pending.
- User request (2026-12-15, after seeing the nested session with its gaps fixed to the session's 4 px): about 15 px between bars and windows. `bars.windowGap` (default 11 px, plus Hyprland's `gaps_out`; follows the interface scale) is added to each always-visible bar's exclusive zone, Settings → Bars → Windows; `tst_barLogic` updated; nested run: reserved 41/49 px, about 15 px visible.
- Steps 4-5 (2026-12-16, ff8d310): `TextLabel` `size: "display"` and `heading` (`fontHeading`, `headingWeight` 600); Settings section header and dashboard greeting at `display`, panel, subpanel and dialog titles at `xl`, all `heading`. `fonts.interface`, `fonts.headings`, `fonts.numbers` (settings kind "font", `FontPicker`, `fontLogic.js`). Tests `tst_themeLogic` `test_fonts`, `tst_settingsLogic` `test_fontField`, `tst_fontLogic`; full `check.sh` 81 passed. Nested capture: fonts set by IPC (Adwaita Sans, Noto Serif, JetBrains Mono) applied at once, then reset to defaults. Weather maximum/minimum left proportional (words, not live values). High contrast checked by the user. Pending: the user's check of the picker (search, click, arrows + Enter) and of the headings, planned for 2026-12-17; then close P5-015.
- 2026-12-17 (user request): the font choice is a drop-down: a box with the current family in its own font and a chevron; the list (search + families) floats over the settings window, below the box or above when there is more room, closed by Escape, a click or wheel outside, or a window resize. Fixed: the list showed only "System default" because `Qt.fontFamilies()` is a Qt string list, not an Array (`fontLogic.rows` now takes any list; test `test_qtStringList`). Visual check `tests/visual/FontPickerPreview.qml` captured in a nested run. User check (2026-12-17): drop-down and font changes ok ("si cambia todo bien podemos cerrar"). P5-015 COMPLETED.

## P5-016 — Window Effects and Rules

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P5-030 (the same way of applying live)

**Description:**

Blur, transparency and other effects per application through Hyprland window rules (§8.5).

Rescoped by the user (2026-12-22), replacing the plan of a rules file included by the user's configuration (and the block on the real session): rules are kept in mao-shell's configuration and applied live with `hyprctl eval` (`hl.window_rule`), at start, on every change and after a configuration reload, like the window look (P5-030). Settings has general rules for every window and rules for specific applications, as the user's `windowrules.lua` does today, and an "Import" that reads a Lua file chosen in a file dialog (never changed) and puts the chosen rules into mao-shell, replacing mao-shell's rules of the same name (user decision 2026-12-22). mao-shell's default rules are the user's current ones (the seven importable rules of their `windowrules.lua`).

Split by the user's request (2026-12-22): the global Hyprland settings (decoration, general and groups, animations, input and the rest, with the user's values as defaults, imported from a Lua file the same way) are a task of their own, to plan next.

User decision (2026-12-22): `~/arch-dotfiles` (where `~/.config/hypr` points) is only a reference and will disappear when mao-shell replaces the user's setup, so nothing is written there: no "Save to Hyprland" in this task. Where the Hyprland configuration lives after the switch, and whether mao-shell's rules are also written to it, is decided in Phase 8 (installation). Effects and behaviour wanted (user decision 2026-12-22, "all possible"): opacity (active and inactive), blur, shadow, border size and colour, rounding, dim, animations, opaque, xray; float, fullscreen, maximize, pin, centre, size, workspace, monitor, idle inhibition.

Known (2026-12-22, nested Hyprland 0.57 and read-only inspection): `hl.window_rule({ name, match = { class, title, ... }, <props> })` through `hyprctl eval` applies at once, also to open windows; the same name redefines it (properties not given keep their value, so a redefinition sets every managed property); `enabled = false` turns it off; later rules win over earlier ones. Accepted: `opacity` ("a i"), `no_blur`, `no_shadow`, `border_size`, `border_color`, `rounding`, `rounding_power`, `no_dim`, `dim_around`, `no_anim`, `animation`, `opaque`, `xray`, `force_rgbx`, `decorate`, `float`, `fullscreen`, `maximize`, `pin`, `center`, `size`, `workspace`, `monitor`, `idle_inhibit`, `keep_aspect_ratio`, `stay_focused`, `no_initial_focus`, `immediate`; not `no_border`. `hyprctl -j getprop <window> <prop>` reads a window's effective value; there is no command that lists the rules. The user's rules are in `~/.config/hypr/configs/windowrules.lua` (required from `hyprland.lua`), plain `hl.window_rule` calls plus a local helper for layer rules; `lua` 5.4 is installed. `~/.config/hypr` is a link into the user's `~/arch-dotfiles` Git repository.

**Steps:**

1. `windowRuleLogic.js` and `WindowRuleService.qml`: the property catalogue (name, kind, range), rules `{ name, match: { class, title }, props }` in `windowRules.general` and `windowRules.apps`, checked; applied live (names `mao-...`, or the user's name for an override), removed with `enabled = false`, applied again on `configreloaded`; IPC. Unit tests and an integration test with a fake hyprctl.
2. Import: the user's Lua rule files run by `lua` with a stub `hl` that only records `window_rule` calls (no `io`, `os` or `require` of anything else; a time limit), giving `{ name, match, props }` per rule; unreadable rules are listed as such; the chosen ones are copied into `windowRules` (general when they match every class). Unit tests with sample files.
3. Settings → Window rules: general rules and application rules; an editor with the properties as controls; the "Import" list of the user's rules; the open applications with their effective opacity and blur (`getprop`) to start a rule from.
4. Docs (COMPONENT_SPECS §8.5, DESIGN_PATTERNS, CHANGELOG); nested check with test windows; user check, and in the real session when the user uses mao-shell there.

**Acceptance criteria:**

- [x] General and per-application rules made and changed in Settings apply at once to the windows, without writing any file.
- [x] The user's own rules can be imported into mao-shell from their Lua files, which are only read.
- [x] The properties listed above can be set; refused values never reach Hyprland.

**Validation:**

- Unit and integration tests (fake hyprctl, sample Lua files); nested session with test windows; user check.

**Evidence:**

- Step 1 (2026-12-22): `services/hyprland/windowRuleLogic.js` (property catalogue, checks, Lua built only from checked values, general rules first) and `WindowRuleService.qml` (config `windowRules.rules`; each change applies under new names `mao-<generation>-<name>` in one `(function() ... end)()` eval and turns the previous names off; names kept in `$XDG_RUNTIME_DIR/mao-shell/window-rules-<instance>.json` so a restarted shell turns them off; applied again on `configreloaded`; IPC `windowRules status|refresh`). Unit `tst_windowRuleLogic.qml`; integration `window-rules.sh` (fake hyprctl). Nested Hyprland with a test window: general and per-application rules applied at once, removed properties back to their values, the user's session unchanged. Found on the way: qmllint 6 crashes on a `try/catch` inside a `switch` case in QML (moved to a function).
- Step 2 (2026-12-22): `services/hyprland/windowRuleReader.lua` runs the user's `hyprland.lua` in a sandbox (`hl` a stand-in that only records `window_rule`; `require` only under the configuration's directory; `os.getenv` "" and `io.open` nil; no `load`, `os.execute`, `debug` or `package`; a step limit); `windowRuleLogic.parseUserRules` and `withImported`; `WindowRuleService.readUserRules()`, `userRules`, `importRules(names)`; `run-nested.sh` passes the user's configuration path (`MAO_SHELL_HYPR_RULES_CONFIG`). Unit tests with the reader's output; integration: a sample configuration whose module tries to write a file, run a command and require outside its directory (none happens), import into `windowRules.rules` and applied. The user's real configuration (read only, from the nested shell): 9 rules, 7 importable; `suppress-maximize-events` (`suppress_event`) and `fix-xwayland-drags` (match on xwayland, float, fullscreen, pin; `no_focus`) are not, with the reason.
- Step 3 (2026-12-22): Settings → Windows → Window rules (`modules/settings/WindowRuleEditor.qml`, field kind `windowRules`): general and application rules (on/off, edit, move within their group, remove), "+ General rule", a new application rule from a typed class; the editor with name, class and title and every property (Yes/No and options with none marked for "unchanged", numbers and text empty for "unchanged"); the open applications with their opacity and blur now (`WindowRuleService.readOpenEffects`: `hyprctl -j clients`, then `getprop address:<a>`) and "Make a rule"; the import list of the user's rules (chosen ones imported; already imported ones marked, not importable ones with the reason). Seen in the nested session on a tall preview output with the user's rules imported. Full `scripts/check.sh`: 95 passed, 0 failed.
- User feedback on step 3 (2026-12-22): import from a file chosen in a dialog (`zenity --file-selection`, Lua files only; zenity installed, kdialog not), replacing rules of the same name (`windowRuleLogic.withImported`) and marking them "Replaces mao-shell's"; the user's seven importable rules are mao-shell's defaults (`config/defaults.json`). The keyboard and window look tests' fake hyprctl only handle their own `eval` now (the default rules eval at start). Integration: a fake zenity picks a file whose rule replaces the one of the same name. Full `scripts/check.sh`: 95 passed, 0 failed.
- Rule monitor chosen among Hyprland's connected monitors (a96583b, user request 2026-12-22).
- User check (2026-12-22): the rules editor used in the nested session ("esta bastante guay", its import changed as asked) and in the real session with `scripts/test_shell.sh` (the monitor list shows the real monitor); "parece que funciona todo bien lo que voy testeando".
- Step 4 (2026-12-22): docs `COMPONENT_SPECS.md` §8.5, `DESIGN_PATTERNS.md` (window rules), `CHANGELOG.md`. Full `scripts/check.sh`: 97 passed, 0 failed.

## P5-017 — Lock Screen

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P5-004

**Description:**

A mao-shell lock screen with `WlSessionLock` and PAM (§30), offered beside the user's hyprlock until they choose.

Inspection (2026-12-18): Quickshell 0.3.2 has `WlSessionLock`/`WlSessionLockSurface` (`Quickshell.Wayland`) and `PamContext` (`Quickshell.Services.Pam`: `config`, `configDirectory`, `user`, `start()`, `respond()`, `completed(result)`, `error`). `PamContext.configDirectory` lets mao-shell ship its own PAM file (`config/pam/mao-shell-lock`, `auth include login`, the same as `/etc/pam.d/hyprlock`) without touching `/etc/pam.d`; tests point it at a directory with `pam_permit`/`pam_deny`. Today nothing in mao-shell locks: the dashboard's lock quick action is hidden until a lock exists; hyprlock is the user's locker.

**Steps:**

1. `services/session/LockService.qml`: `lock()`, `locked`, `available` (Wayland), `submit(password)` through `PamContext` (the password only handed to `respond()` and cleared at once, never logged or kept), `busy`, `message`, `failures`; unlocks only on `PamResult.Success`. PAM directory overridable for tests (`MAO_SHELL_PAM_DIR`). Headless test of the authentication with a probe module (permit, deny, wrong then right).
2. `modules/lock/`: one `WlSessionLockSurface` per monitor: the current wallpaper blurred (or the palette), large clock, date, weather, battery when there is one, password field (focused, Enter submits, Escape clears), failures shown; follows reduced motion.
3. Ways to lock: IPC `lock lock`, global shortcut `mao-shell:lock` (no bind added: the user's own binds and hypridle keep hyprlock until they choose), the dashboard's lock quick action, the power menu.
4. Nested checks: every monitor covered (with a second virtual output), wrong and right password with the real PAM stack typed by the user, killing the shell while locked leaves the nested session locked.
5. Docs (COMPONENT_SPECS §30, DESIGN_PATTERNS, CHANGELOG); user check.

**Acceptance criteria:**

- [x] Locks every monitor; unlocks only after PAM success; a crash leaves the session locked (compositor behaviour verified).
- [x] Password never logged or kept; failed attempts shown; lock quick action and shortcut.

**Validation:**

- Nested run only (never the real session without authorization); PAM tested with a test service; user check.

**Evidence:**

- Commits `cc6527d`, `1e9ae8a`, `31668f6` (steps 1-3), `fe5b722`, `44b1ab9`, `7110844`, `40cb2dd`, `9308032`, `18899c4`, `8e26726`, `1b891a2` (fixes and the transitions the user asked for). The PAM file of mao-shell's own (`config/pam/`) was dropped: with a custom `configDirectory` PAM looks for `include login` inside that directory and refuses (PAM_PERM_DENIED); the system service `login` in `/etc/pam.d` is used instead.
- Unit and integration: `tests/integration/lock-service.sh` (pam_deny refuses and counts, pam_permit unlocks, no password in the log, no unlock or password through IPC); full `scripts/check.sh` 85 passed.
- Nested (2026-12-18/19): a second virtual output (`LOCKTEST`) is locked as well; the user unlocked with their real password through the system PAM stack after wrong attempts were shown; `kill -9` of the shell while locked leaves Hyprland's "lockscreen app died" screen (session still locked); a reload while locked shows the same notice (limitation, §30.3). Lock and unlock transitions recorded frame by frame with grim on the virtual output (no flat frame, no desktop flash, continuous brightness).
- User check: "vale la podemos dar por valida" (2026-12-19), after the entry from the power menu and the unlock were tuned at their request.
- Not done: nothing binds `mao-shell:lock` or hypridle (hyprlock stays the user's locker until they choose); the wallpaper blur is fixed, not configurable; `misc:allow_session_lock_restore` and a `noanim` layer rule for `mao-shell-curtain` are not applied (Hyprland configuration).

## P5-018 — Activity Profiles and Automations

- **Status:** COMPLETED
- **Priority:** LOW
- **Dependencies:** P5-013, P5-019

**Description:**

Activity profiles and application-based automations (§28).

Scope agreed with the user (2026-12-19): an activity profile (Gaming, Work, Study…) is a combination, each part optional ("leave as it is"): a visual profile, a bar layout profile, a palette, Do Not Disturb on or off, and one of the user's launcher actions (P5-019) run when it is switched on. Profiles are created, renamed, duplicated, deleted and switched in Settings; "None" puts back what was there before the first profile was switched on. Automatic switching by rules, each off until the user turns it on: the application that triggers it, the profile, whether to go back to the previous profile when the application closes, and a priority (the list's order). A manual switch while a rule is in charge ends that rule's going back.

**Steps:**

1. `services/session/activityLogic.js` (pure: check profiles and rules, which rule is in charge for the open applications, what to switch to) and `ActivityService.qml`: `switchTo(name)` applies the parts through their services (SettingsService for the visual profile, LayoutService, PaletteService, DoNotDisturbService, ActionService), keeps the state before the first profile to go back to with "None", follows WindowService's open applications for the rules (automatic switches never ask about an unsaved bar layout: the layout part is skipped and logged). Config `activity.{active, profiles, rules}`. IPC `activity list|switch|status`. Unit tests and a headless integration test.
2. Settings → Activities: the profiles (add, rename, duplicate, delete, switch, each part chosen) and the rules (application, profile, go back, on/off, order).
3. Ways to switch: launcher quick actions ("Activity: Gaming"), an action step `activity:<name>` for the custom actions, a dashboard tile.
4. Docs (COMPONENT_SPECS §28.3-28.4, DESIGN_PATTERNS, CHANGELOG); nested check; user check.

**Acceptance criteria:**

- [x] Profiles created, renamed, duplicated, deleted and switched; parts applied only through their services; "None" goes back.
- [x] Rules off by default, each turned on by the user; priority by order; going back on close when asked; a manual switch wins.

**Validation:**

- Unit and headless integration tests (fake windows through the service's test hook); nested check; user check.

**Evidence:**

- Commits `4352edf` (step 1: ActivityService, activityLogic, IPC), `baf8ba3` (step 2: Settings → Activities) and `25a9e84` (step 3: launcher quick actions, activity dashboard tile); docs `f154141`. Fixes after the user's check: `3e75a53` (editors' lists arrived as a V4Sequence and were refused as the wrong type; hint and link to the launcher actions) and `3c642f5` (an action's app step does not open an application that already has a window, user request).
- Unit: `tst_activityLogic.qml`, `tst_launcherActions.qml` (activity entries), `tst_dashboardLogic.qml` (`activityChoices`). Integration: `tests/integration/activity-service.sh` (parts applied and the action run, "None" puts back, rules off do nothing, open application switches and closing goes back, a manual switch wins, unknown profile refused). Full `scripts/check.sh` 89 passed (2026-12-19, after the fixes); `tst_settingsLogic.qml` covers a list from a signal, `tst_applicationLogic.qml` `isOpen`.
- Nested (2026-12-19): "activ" in the launcher lists "Actividad: Juego / Trabajo / Estudio"; the 2×1 tile shows "Ninguno" and the profiles with the active one marked. User: "lo veo bastante bien".
- User check in nested after the fixes (2026-12-19): editors, rules and the profile action (an application already open not opened again): "funciona bien, perfecto, me gusta".
- Not done: switching a profile off does not close what its action opened; known since P5-019, "activ" also finds "Desactivar Bluetooth" (word inside a word).

## P5-019 — Custom Launcher Actions

- **Status:** COMPLETED
- **Priority:** LOW
- **Dependencies:** P4-004

**Description:**

User-defined commands and actions in the launcher (§19.9).

Scope agreed with the user (2026-12-19): an action has a name, a keyword, a description, an icon, a "ask before running" switch, an optional global shortcut and an ordered list of steps. Step types: open an installed application, a mao-shell action (the launcher's quick actions: Do Not Disturb, Wi-Fi, Bluetooth, audio device, panels, session; plus visual profile and palette), a command of the user's own (a program and its arguments, run without a shell), and opening a file, folder or web address (xdg-open). Edited in Settings → Launcher. The shortcut is a global shortcut `mao-shell:action-<keyword>` the user binds in Hyprland (nothing is bound automatically).

**Steps:**

1. `services/applications/actionLogic.js` (pure: validate and normalize `launcher.actions`, step types, the built-in action ids, search) and `ActionService.qml`: the launcher's quick-action runner moves here from `LauncherView` (shared by the launcher and the custom actions); `run(keyword)` asks first when the action says so (`PanelService.confirm`), then runs the steps in order through the services (commands with `Quickshell.execDetached`, argument list, checked with `commandLogic.validateCommand`); global shortcuts through `HyprlandService` (no import cycle); IPC `actions list|run`. Unit tests and a headless integration test (a command step that leaves a file, confirmation accepted and cancelled, invalid entries dropped).
2. Launcher: the custom actions in the search (name, keyword, description; the exact keyword first), run with Enter.
3. Settings → Launcher → Actions: an editor (add, delete, move; name, keyword, description, icon, confirmation, shortcut; steps added, ordered and removed, each with its type and value: an application picker, a choice of mao-shell actions, a command line, a path or address).
4. Docs (COMPONENT_SPECS §19.9, DESIGN_PATTERNS, CHANGELOG); user check.

**Acceptance criteria:**

- [x] Defined in the settings, run without a shell, confirmed when marked dangerous.
- [x] Steps run in order through the services; invalid actions or steps are ignored with a log line, never run.
- [x] Found in the launcher by name or keyword; optional global shortcut.

**Validation:**

- Unit and headless integration tests; nested check; user check.

**Evidence:**

- Commits `91ddbb0` (step 1: ActionService, actionLogic, the launcher's quick actions run through it, shortcuts through HyprlandService) and `333524d` (steps 2-3: launcher search, Settings editor).
- Unit: `tst_actionLogic.qml` (normalize, steps, check, labels, search, command lines, keywords); `tst_settingsLogic.qml` updated. Integration: `tests/integration/action-service.sh` (invalid actions logged and never run, steps in order after a failing one, confirmation cancelled and accepted, xdg-open with the target, unknown keyword refused). Full `scripts/check.sh` 87 passed.
- Nested (2026-12-19): Settings → Launcher → Actions lists the actions; "ga" in the launcher shows the custom action first; running it shows "¿Ejecutar «Modo juego»?"; `hyprctl globalshortcuts` lists `mao-shell:action-gaming`. User check of the editor and runs: "funciona como describes :D".
- Not done: nothing is bound in Hyprland (the user binds `mao-shell:action-<keyword>`); there is no wait step; a command's output is not shown (it runs detached).

## P5-020 — Usage Statistics

- **Status:** COMPLETED
- **Priority:** LOW
- **Dependencies:** P4-004, P5-019

**Description:**

Local usage statistics (§33).

Scope agreed with the user (2026-12-19): how many times applications are launched, actions are run and panels are opened, seen in Settings with the periods 7 days, 30 days and all. Counts only, no time of use. Kept only on this computer, never sent anywhere; collection can be turned off and the history cleared. The launcher keeps ordering applications by its own counts (`usage.json`, ApplicationService), turned off and cleared with the same switch and button.

Scope extended by the user (2026-12-20): screen time too. The time of the current session (since login, logind's session `Timestamp`) and the time each application was in use, for the current session, 7 days, 30 days and all; the counts get the "session" period as well. An application is in use while its window has the focus and the user is not idle (Quickshell `IdleMonitor`, 5 minutes, respecting idle inhibitors such as a playing video).

Planned (to confirm on screen with the user): a panel is counted when it is opened by a click, a shortcut or IPC, not when hovering a bar only peeks at it; actions are the user's custom actions and the launcher's quick actions.

**Steps:**

1. `services/usage/usageLogic.js` (pure: record a use in a day, totals for a period, keep the last 30 days per day plus running totals for "all", bounded, parse and serialize with a version) and `UsageService.qml`: `record(kind, id)` for `app`, `action` and `panel`, written to `$XDG_STATE_HOME/mao-shell/statistics.json` (few writes, batched), nothing recorded while `usage.enabled` is off, `clear()`; the new directory added to `DESIGN_PATTERNS.md` §20. Callers: ApplicationService.launch, ActionService (custom and quick actions), PanelService.open (not `hover`). IPC `usage status|top <kind> <period>|clear`. Unit tests and a headless integration test.
2. Settings → Statistics (or a block of an existing section): the switch, the period (7 days, 30 days, all), the most used applications, actions and panels with their counts, and "Clear history" with a confirmation.
3. Screen time: usageLogic `addTime` (seconds per application per day, in the session and in the totals), the session bucket keyed by logind's session timestamp (reset by a new session), periods "session", "7", "30", "all"; UsageService follows the focused window and IdleMonitor (each stretch capped so a suspend is not counted), writes at most every few minutes for time alone; Settings → Statistics shows the session's length and active time and the applications by time. Unit and integration tests.
4. Digital wellbeing (user request 2026-12-20): a bar widget `wellbeing` (today's time in use beside the icon; its panel `WellbeingCard` with today's time, the session's length, the applications used most today and a way to Settings → Statistics) and a dashboard tile (1×1, 2×1, 2×2, 4×1); the period "today"; `UsageBars` shared by both.
Break time (user request 2026-12-20): the time with mao-shell's lock screen up counts as a break (`rest.lock`, `usageLogic.addRest`; LockService binds `UsageService.resting`), not as application time; shown in Settings → Statistics, the wellbeing panel and the tile.
5. Docs (COMPONENT_SPECS §33, DESIGN_PATTERNS, CHANGELOG); nested check; user check.

**Acceptance criteria:**

- [x] Applications, actions and panels counted locally; periods 7 days, 30 days and all shown in Settings.
- [x] Screen time: the current session's length and the time per application for the session, 7 days, 30 days and all; idle time not counted.
- [x] Digital wellbeing bar widget with its panel and dashboard tile.
- [x] Collection can be turned off (nothing recorded while off) and the history cleared, the launcher's counts included.

**Validation:**

- Unit and headless integration tests; nested check; user check.

**Evidence:**

- Commits 55472af (step 1), 7ee061c (step 2, Settings → Statistics), 1e37c8d (step 3, screen time), c3991bb (step 4, wellbeing widget, panel and tile), 59a52b3 (locked time as a break), c755b49 (session ring), 89e347d (user feedback 2026-12-22: session length as a heading, one colour range from the palette, ring and legend lit together on hover, 1×1 tile as a ring with `compactText`, and the panel closing on the way to it: its content declared `parts`, which PanelHost reads as a stepped shape, now `sessionParts`).
- Unit: `tst_usageLogic.qml` (records, periods, pruning, time, rest, `sessionShares`, `partColor`, `duration`, `compactDuration`, parse). Integration: `usage-service.sh` (counts written and read again, focused time for the session and totals, locked time as a break, nothing counted while off, clear empties the statistics and the launcher's `usage.json`). Full `scripts/check.sh`: 91 passed, 0 failed (2026-12-22).
- Nested checks with sample data (2026-12-20 to 2026-12-22): Settings → Statistics, the widget's panel and the tile at 1×1, 2×1, 4×1 and 2×2 seen on screen; the hover path from the widget into its panel simulated with the nested pointer (closed before the fix, stays open after). User check of the panel, the tiles, the colours and the hover lighting (2026-12-22).
- Docs: `COMPONENT_SPECS.md` §33.1 and §9 additional widgets; `DESIGN_PATTERNS.md` (usage statistics; panel content must not use `parts` for anything else); `CHANGELOG.md`.

## P5-022 — Timer and Stopwatch in the Clock Panel

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-015

**Description:**

User request (2026-12-07): a countdown timer and a stopwatch in the clock panel (§16.2). When the timer ends, a notification and a short sound. While one runs, the clock in the bar shows its time next to the hour.

**Acceptance criteria:**

- [x] `TimerService` (services/timer/) holds the timer (set, start, pause, resume, reset; finished) and the stopwatch (start, pause, reset), measured from the system clock and ticking only while one runs; IPC `timer`.
- [x] When the timer ends: one notification through `notify-send` and the freedesktop sound `alarm-clock-elapsed` through `pw-play` (`timer.sound` setting); each is skipped, with a log line, when its tool or file is missing.
- [x] Clock panel: a timer and stopwatch card (presets, minutes and seconds, start/pause/reset), usable with the keyboard.
- [x] Bar clock: the timer's remaining time (else the running stopwatch) next to the hour.

**Validation:**

- Unit tests of the logic; headless integration test with fake `notify-send` and `pw-play`; nested run; user check.

**Evidence:**

- `services/timer/TimerService.qml`, `timerLogic.js`: times from the system clock, tick 250 ms (100 ms while the stopwatch runs) only while one runs; IPC `timer` (status, set, start, pause, resume, reset, stopwatch start/pause/reset). `TimerCard.qml` (presets 1/5/10/25 min, ±1 min, wheel over minutes or seconds, progress meter, start/pause/resume/reset; stopwatch with tenths). Unit: `tst_timerLogic.qml`. Integration: `timer-service.sh` (fake notify-send and pw-play: one notification and one sound per end, none with `timer.sound` off, pause keeps the time, stopwatch).
- User feedback (2026-12-07): a timer widget of its own (`Timer.qml`, type `timer`, its panel the same card, its time next to the icon) and a clock setting `timer` (default true) to keep the card in the clock's panel and the time next to the hour; Settings → Timer with the sound switch.
- User feedback (2026-12-07, later): the per-clock `timer` option becomes the global setting `timer.withClock` (Settings → Timer, "Join to the clock", default off): the clock shows `TimerBadge` next to the hour and the card in its panel. A click on the badge (widget or clock) starts, pauses or resumes the timer (`TimerService.toggleTimer`, IPC `toggle`), a right click pins the panel. `timer.defaultMinutes` (default 5, 1-1439) is the duration a stopped timer takes. Integration: `timer-service.sh` (default followed while stopped, kept while running; click cycle).
- User feedback (2026-12-07, later): joined to the clock the badge sits before the hour (after the weather), with its icon (first dropped, then asked back); the running time sits on a pill tinted with the palette's `accent` (Wallust), its text in the readable `text` tone (DESIGN_PATTERNS: accent is only guaranteed for indicators); dimmed when paused.
- User check (2026-12-07): timer widget, joined to the clock with its icon, click to start, default duration, accent pill and the end notification and sound accepted in the nested session.

## P5-023 — Sound Ring in the Volume Wheel

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P5-011

**Description:**

User request (2026-12-08): the sound panel's volume wheel (the output dial) gets a circular visualizer, a ring that moves with the sound, using the same audio data as the bottom bar's wave (VisualizerService, one cava). Idea taken from Cavasik's circle modes; drawn with our own shader, no code copied (Cavasik is GPL-3). (A first try put the ring round the bar's speaker icon; the user meant the panel's wheel, so it was moved there.)

**Acceptance criteria:**

- [x] A ring inside the audio panel's output dial, from VisualizerService's values; no second capture.
- [x] Wallust colours (the palette's accent); on/off settings for the ring and the volume wheel (Settings → Sound: `audio.ring`, `audio.dial`; without the wheel the ring takes its place); nothing moves with reduced motion or animations off, and nothing runs while no sound plays.
- [x] The dial's drag, keys and mute button keep working; the ring takes no input (a ShaderEffect under the dial).
- [x] CPU cost measured and acceptable.
- [x] User check.

**Validation:**

- Nested run with sound; CPU measured; user check.

**Evidence:**

- `assets/shaders/ring.frag`: radius from the 24 spectrum values round the circle (lowest at the top, mirrored), a soft fill from the quiet circle out to the line. `AudioDashboard.qml`: the ring under the dial (inside its arc), a `VisualizerConsumer` while the panel is open. Settings → Sound: "Volume dial" (`audio.dial`) and "Sound ring" (`audio.ring`), both on by default. The bottom bar's wave setting (`visualizer.enabled`) now only gates the wave's own consumer, so the ring works with the wave off (user report, fixed and checked in the nested run).
- Nested run (2026-12-08) with the user's sound: the panel opened through IPC, the ring drawn and changing between captures, also without the wheel, with neither (number and mute only) and with the bar's wave off; no warnings. Full `check.sh`: 79 passed. User: likes it; CPU still to measure.
- CPU (2026-12-08, nested run with the user's music, 20 s samples, two rounds): quickshell 16.4 / 16.2 % with the panel open and the ring on, 11.1 / 10.6 % with the ring off, 10.5 / 10.2 % with the panel closed: about 5.5 points, only while the panel is open; cava 2.6 % (one capture, 30 fps). User: cost and ring accepted; COMPONENT_SPECS §11.3 updated.

## P5-024 — General Dashboard Redesign

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P5-012 (comes out of its dashboard pass)

**Description:**

User decisions (2026-12-10): the General Dashboard's main view becomes editable inside the panel and more striking, with all four directions they chose: a header made from the wallpaper, a grid of tiles of several sizes, live visual data and organic shapes; the panel also grows out of the bar like the widget panels, and its size is set by the user. The Control Center view and the subpanels stay as they are. COMPONENT_SPECS §21.4 is updated with the user's agreement as each step lands.

**Steps (each committed on its own once its checks pass):**

1. Grid model: tiles with a type and a size (small 1×1, wide 2×1, large 2×2) packed in as many columns as the panel's width allows; the layout saved in `dashboard.tiles` through ConfigService with the current blocks as the default; pure logic in `dashboardLogic.js` with unit tests.
2. Attached to the bar: the dashboard grows out of the bar from its button like the widget panels (PanelHost, hover swelling, elastic settle), sidebar and subpanels included; opened from the shortcut or IPC without a button on that monitor, it grows from the middle of the right bar. Replaces the floating, detached panel of §21.2 (user decision 2026-12-10).
3. Size set by the user: a handle on the panel's free corner resizes it by dragging (keyboard too), within the monitor's limits; the size is saved (`dashboard.width`, `dashboard.height`) and the grid reflows to it. The size changes only through the user, never with the content.
4. Current blocks as tiles: clock and date, calendar, weather, performance, network, devices, workspaces, active window, files and quick actions, each drawn for the sizes it allows.
5. Header: a blurred crop of the current wallpaper (WallpaperService.current), a large clock, a greeting and the weather over it; it changes with the wallpaper's colour sweep.
6. Live visuals: rings for CPU, memory and GPU and small history graphs (a short history kept by SystemMetricsService only while someone shows it), a media tile with the large cover, and the sound wave inside it (VisualizerService, no second capture).
7. Editing inside the panel: a pencil button enters edit mode; tiles are dragged to a new place, change size, are removed, and are added from a list of the missing ones; Done or Escape leaves; keyboard: arrows move the selected tile, a key changes its size, Delete removes it.
8. Organic shapes: tiles with soft irregular curved edges and a slow, subtle movement (shader), only while the panel is shown, still with reduced motion and with animations off.
9. Documentation (spec §21.2, §21.4, changelog) and the user's check.
10. Free tile size (user feedback 2026-12-10, replaces the − and + buttons): a tile is `w`×`h` cells within its type's limits, resized in edit mode by dragging a grip on its corner (snapping to cells, others make room) or Shift + arrows; content adapts to its size; saved layouts with small, wide or large are converted.
11. Tile options and the sound tile: a gear on each tile in edit mode opens its options; the sound tile shows the output and microphone volume as the volume wheel (with the sound ring), sliders, the sound wave (wave, travelling wave or bars) or the ring alone, chosen there.
12. More tiles (user request 2026-12-10: every bar widget that makes sense, with the useful part of its panel): music, Bluetooth, notifications, timer, updates, clipboard, open and favourite applications, and the remaining widgets.
13. Content that fills its tile (user feedback 2026-12-11: at 2×2 some tiles, such as the weather, leave empty space): each tile draws from the room it has, not from a size name; lists show as many rows as fit, the main value grows with the tile, each extra cell adds the next layer of detail, and a type only offers the sizes that have something to show. Per-tile plan agreed with the user in conversation (weather now + hours + days at 2×2, workspaces with their apps' icons, network speed, timer progress ring...).
14. Every bar widget as a tile (user request 2026-12-11): the ones still missing (active window, keyboard layout, do not disturb, keep awake, screenshot, power, tray, launcher search); the dashboard button is left out. Workspaces and open applications are one tile (user decision 2026-12-11): the workspace segments centred and, at 4×1 and 2×2, the open applications below them grouped by workspace, the active workspace's group wrapped in the accent colour; saved `openApps` tiles become `workspaces`.

**Acceptance criteria:**

- [x] The layout is edited inside the panel with the pointer and the keyboard, saved, and kept after restarting.
- [x] The panel grows out of the bar like the widget panels, and its size is set by the user and kept.
- [x] Header, grid, live data and organic shapes as described, in Wallust colours.
- [x] Nothing samples or animates while the panel is closed; CPU measured while open.
- [x] Reduced motion and animations off respected; missing services hide or dim their tiles.
- [x] User check.

**Validation:**

- Unit tests of the grid and layout logic; integration test of the saved layout; nested runs with fakes; CPU measured; user check.

**Evidence:**

- Step 1 (4b0f61a): `dashboardLogic.js` tile grid (`normalizeTiles`, `columnsFor`, `pack`, editing helpers), `dashboard` defaults in `config/defaults.json`; unit tests.
- Step 2: `DashboardPanel.qml` (sidebar, views and subpanels in one bar panel; `mainSize`, `panelLayout` in `dashboardLogic.js`, unit tests); `PanelService.registerPanel`, `WidgetHost.panelName`, `BarFrame` anchor in the middle of the right bar; `Dashboard.qml` registers the panel instead of a `LateralPanel`. Nested run: opened by IPC it grows out of the right bar's button and joins the top bar; two subpanels open inside it on the left. Full `check.sh`: 79 passed.
- Step 2, user feedback (2026-12-10): a confirmation asked from the dashboard (empty the trash) is drawn over it and the panel stays open (`PanelService.dialogInPanel`, was `surfaceOpen`); subpanels are as tall as the tallest open one's content, and their back button is a small chevron; the panel's subpanel strip is only as tall as they are, a stepped shape drawn by the frame (`barLogic.tabPieces`, `tabOutline` pieces, `PanelHost.parts`, input region per part; unit tests); width and strip height move with the panel timing instead of jumping (`DashboardPanel.shownWidth`, `shownSubHeight`, `animatesSize` makes PanelHost follow the content as it is); a new subpanel appears only once the panel has made room for it (`sizeSettled`) (later feedback). Nested run: trash confirmation over the open panel with two subpanels, cancelled with `back`, panel and subpanels still open, trash untouched. Full `check.sh`: 79 passed.
- User review of all tiles (2026-12-11, nested run with every fake): the user finds the dashboard good overall; some widgets shown in the panel need refining (details to be given by the user).
- Step 14, workspaces and open applications merged (2026-12-11): `WorkspacesTile.qml` (segments centred; groups of application icons per workspace below at 4×1 and 2×2, active group in accent, a click focuses the window and closes the panel), `HyprlandService.workspaceApps`/`focusApp`, `workspaceLogic.appsByWorkspace`/`nextAddress` (unit tests), `dashboardLogic` `MERGED_TYPES` converts `openApps` (unit test), `OpenAppsTile.qml` removed. A first design with one card per workspace was discarded by the user. Nested run with three test windows: user ok.
- Step 13 (2026-12-11): weather tile drawn from its room (91188e6: 2×2 now, humidity, wind, feeling, hours and days, compact rows when both do not fit; 1×2 forecast rows as many as fit; 4×1 as many slots as fit); clock and performance centred and larger with room (clock time grows with the height; performance larger text and bars at 2×2). Nested captures of each size; user ok. Remaining tiles (timer, network, devices, actions, files, Bluetooth, notifications, updates, clipboard, favourites, media, calendar): content centred (`DashboardBlock.centerContent`, by visible children) and lists as long as fit (`rowsThatFit`); media 2×2 stacked; timer presets fixed (they are seconds); captured on a headless output of the nested Hyprland; full `check.sh` 80 passed; user ok.
- Tile background (user request 2026-12-11): filled or transparent (no border), panel-wide (`dashboard.background`, edit-mode button) and per tile (common `card` option: auto, filled, transparent; `dashboardLogic.cardFilled`, unit tests). Nested capture; user ok.
- Step 14, missing tiles (2026-12-11): active window, launcher search, keyboard layout, Do Not Disturb, keep awake, screenshot, power and system tray (`WindowTile`, `LauncherTile`, `KeyboardTile`, `DoNotDisturbTile`, `KeepAwakeTile`, `ScreenshotTile`, `PowerTile`, `TrayTile`; shared `TileButton`, `TileRow`). Tray menus stay on the bar. Nested captures of each size (fake tray); clicks not exercised by hand; user ok.
- Step 6, live visuals (2026-12-11): `components/indicators/Ring.qml` and `Sparkline.qml`; `SystemMetricsService.history` (CPU, memory, GPU; 60 samples kept only while the service is active, cleared when it stops; `metricsLogic.pushHistory`, `gpuPercent`, unit tests); performance tile options `view` (bars, numbers, rings) and `history` (graph beside the values at 4×1, below them at 2×2, scaled to the history); media tile option `wave`: the sound wave faint behind the title and controls, from the shared VisualizerService. Nested captures of rings and graph; the wave seen only flat (fake players make no sound). CPU of the nested shell with the panel open 5–7 % and closed about 7 % (two 5 s `top` samples, indicative only). Full `check.sh`: 80 passed. User ok.
- Step 5, header (2026-12-14): `DashboardHeader.qml` above the tiles: the current wallpaper (WallpaperService.current, decoded 640 px wide) blurred and cut to the panel's corners, the palette's colours when there is none; greeting (`dashboardLogic.greetingPeriod`, unit tests), large clock, date, and the weather on the right. A new wallpaper is wiped in from the left over `paletteDuration` while the bars sweep their colours (at once with less motion). Out of editing the pencil sits on the header; in edit mode a "Header: on/off" button sets `dashboard.header` (default on). Media tile wave and bar wave seen moving with real Spotify playback (user's permission, 2026-12-14). Nested capture of the header with two wallpapers; the wipe itself was not caught on capture. Full `check.sh`: 80 passed.
- Step 8, organic shapes (2026-12-14): `assets/shaders/organic.frag` (rounded rectangle whose edges bend softly from a field of sines, inside the item; whole-number time factors so the phase loops without a jump) drawn by `TileShape.qml` as each tile's card and as its backdrop mask; `dashboardLogic.shapeSeed` (unit test) gives each type its own shape. The bends move one turn in 24 s, stepped every 100 ms by one timer in `GeneralView`, only while the view is shown at the full motion level; still otherwise. CPU of the nested shell (5 s `top` samples, real Spotify playing so the bar wave runs): closed 18.6 %, open 23.8 %, open with reduced motion 1.2 %; at the full frame rate the same was about 36 %, hence the steps. Full `check.sh`: 81 passed.
- Step 9, documentation (2026-12-14): COMPONENT_SPECS §21.4 describes the header, tiles, live visuals, organic shapes and editing (§21.2 was updated in step 2); CHANGELOG entries. Waiting for the user's check of the whole dashboard.
- User check (2026-12-14): header, organic shapes and the music tile with real Spotify approved ("hasta aquí todo bien"). Possible later: a fixed image of the user's choice for the header instead of the wallpaper (not planned; to discuss when the user asks).

## P5-025 — Launcher Redesign

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P5-012 (comes out of its launcher pass)

**Description:**

User request (2026-12-14), after comparing with their rofi launcher (wallpaper half, mode buttons, window mode): a launcher that does more and can sit where the user chooses.

**Steps (each committed on its own once its checks pass):**

1. Mode buttons under the search field: Applications, Windows, Calculator, Files, Clipboard, Commands; a click (or Ctrl+Tab / Ctrl+Shift+Tab) switches mode by changing the prefix and keeps what was typed; the current one is marked. Pure logic in `launcherLogic.js` with unit tests.
2. Windows mode ("w "): the open windows (WindowService), searched by title and application; Enter focuses the chosen one and closes the launcher.
3. Favourites and recent applications: with nothing typed, a row of large icons above the list, the favourite applications (`favorites.apps`) then the last launched ones (usage, local); click or keyboard to launch.
4. Position chosen in Settings → Launcher: centred (as now) or out of any bar, at its start, middle or end (user request 2026-12-14), growing from the bar like the widget panels and the dashboard.
5. Documentation (COMPONENT_SPECS §19, changelog) and the user's check.

**Acceptance criteria:**

- [x] Modes reachable by pointer and keyboard without remembering prefixes; prefixes still work.
- [x] Windows mode lists and focuses real windows.
- [x] Favourites and recent applications shown before typing; nothing new is collected beyond the existing local usage counts.
- [x] The three positions work on every monitor, with the panel motion and reduced motion respected.
- [x] User check.

**Validation:**

- Unit tests for the logic; nested runs with captures; user check.

**Evidence:**

- Steps 1-3 (2026-12-14): `launcherLogic` `MODES`, `modeOf`, `queryOf`, `switchText`, `cycleMode`, `windowQuery`, `searchWindows`, `quickApps` and `applicationLogic.recentIds` (unit tests); `ApplicationService.recent`. Mode buttons under the field (current one marked; Ctrl+Tab / Ctrl+Shift+Tab), windows mode "w " (WindowService; Enter focuses), quick row with favourites then recent applications before typing (click, Ctrl+1..9). Nested captures of the quick row and of the windows mode with two test windows; focusing a window from it not exercised by hand. Full `check.sh`: 81 passed.
- Steps 4-5 (2026-12-14): `launcher.position` (center, bottom, left) in Settings → Launcher; `PanelService.registerPanel(name, component, edge)` and `panelEdge`; `BarFrame` anchors in the middle of every bar for module panels; `OverlayHost.active` (registered as a surface only while active; a fix so that turning it off while being created no longer closes the open panel, caught by tests/integration/panels.sh); `LauncherView.inPanel` (sized from its box, background drawn by the frame). Nested captures out of the bottom and the left bar, and centred again. COMPONENT_SPECS §19.1, changelog. Full `check.sh`: 81 passed. Waiting for the user's check.
- User check (2026-12-14): approved ("está muy bien").
- Any bar and place (user request 2026-12-14): `launcher.position` center, top, bottom, left or right and `launcher.align` start, center or end; `registerPanel(..., edge, align)`, `PanelService.panelAlign`; BarFrame module anchors at the start, middle and end of every bar (`barLogic.MODULE_ANCHORS`; QML's JavaScript has no `flatMap`). Nested captures of top/start, right/end, left/center, bottom/start and bottom/end. Waiting for the user's check.
## P5-026 — Control Center Redesign

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P5-012 (comes out of its Control Center pass)

**Description:**

User request (2026-12-15): the Control Center is the place to change things quickly and to reach settings (COMPONENT_SPECS §21.5); the dashboard is for looking. Everything uses what is installed or already in mao-shell; night light (needs `hyprsunset`) and power profiles (need `power-profiles-daemon`) stay out because they are not installed.

After seeing steps 1-6 (2026-12-15) the user changed the approach: the Control Center becomes a page of tiles like the General one, with control and settings tiles in a proposed layout the user can edit; and the dashboard gets pages: the user can add their own, with the name and icon they choose. Decisions (2026-12-15): General and Control can be renamed, get another icon and have their tiles edited, but not be deleted; pages the user adds can also be deleted. The icon is chosen from a grid of mao-shell's icons (a new page starts with General's icon; an SVG of one's own stays in Settings → Icons). The header (wallpaper and greeting) is an option of each page: on for General, off for Control and new pages.

**Steps (each committed on its own once its checks pass):**

1. Quick toggles row (done; becomes a tile in step 9).
2. Audio device choice (done; DevicePicker, reused by a tile).
3. Shortcuts to mao-shell settings (done; becomes a tile).
4. System applications as icons (done; becomes a tile).
5. Session actions row (done; the existing power tile covers it).
6. Backend names after block titles (done; `DashboardBlock.note`, kept for the control tiles).
7. Pages in the configuration: `dashboard.pages` [{ id, name, icon, header, tiles }], General and Control built in; config v3 migration moves `dashboard.tiles` and `dashboard.header` into the General page. Pure logic with unit tests.
8. Every page drawn by the tile view (GeneralView by page); the panel's view list comes from the pages.
9. Control tiles: quick toggles, one tile per toggle (Wi-Fi, Bluetooth, microphone, game mode; do not disturb and keep awake exist), sound with device choice, brightness (only with a backlight), battery (only with one), settings shortcuts, settings applications; the Control page's proposed layout uses them with the network, Bluetooth and power tiles. ControlView goes.
10. Page editing: add a page (name and icon), rename, change icon from a grid, header on/off, delete own pages; keyboard and pointer.
11. Documentation (COMPONENT_SPECS §21, changelog) and the user's check.

**Acceptance criteria:**

- [x] Every toggle reflects and changes the real state through its service; unavailable ones are dimmed, not hidden silently.
- [x] Device choice, settings shortcuts, system applications and session actions work by pointer and keyboard.
- [x] Nested runs with the fakes never touch the user's real audio, network or Bluetooth.
- [x] User check (2026-12-15: pages, page editor and the Control tiles in the nested session with every fake; ok).

**Validation:**

- Unit tests for new pure logic; nested runs with every fake and captures; full `check.sh`; user check.

**Evidence:**

- Step 1 (2026-12-15, 7a228ff): `QuickToggles.qml` (six TileButtons, six per row or three when narrow), `controlLogic.toggles` (unit tests); the Wi-Fi and Bluetooth switches moved out of their blocks into the row. Nested capture with every fake: Wi-Fi and Bluetooth on, the rest off.
- Steps 2-6 (2026-12-15): `DevicePicker.qml` (current device; with more than one, a click unfolds the list to choose, AudioService.setDefault); settings shortcuts (`controlLogic.SETTINGS_SHORTCUTS`: bars, wallpaper, animations, icons, shortcuts, notifications, tested against settingsLogic's sections) plus an "All settings" button; settings applications as icons (`SettingsApp.compact`, the hovered one named beside the title); session actions row (TileRow, SessionService; dry run in nested sessions); `DashboardBlock.note` with `controlLogic.backend` (PipeWire, BlueZ, NetworkManager while the service is ready). Nested capture with every fake; unit tests 581 passed, qmllint clean. Superseded by the user's new approach (pages of tiles); the code is reused by the control tiles.
- Steps 7-8 (2026-12-15): `dashboard.pages` in the defaults (config version 3); `configLogic.dashboardPages` migration 2 → 3 (unit tests; integration `config-service.sh` section "migration 2 -> 3", the v2 file kept as a backup); `dashboardLogic` `normalizePages`, `pageIcon`, `pageTitle`, `addPage`, `removePage`, `updatePage`, `movePage` (unit tests); every view of the panel is a GeneralView of its page (`pageId` through a Binding; the view list is rebuilt only when ids, icons or names change). The Control page shows its proposed tiles (sound sliders, network, Bluetooth, do not disturb, keep awake, power) until the control tiles of step 9. Nested captures of both pages; qmllint, unit, config-service and panels pass.
- Step 9 (2026-12-15): control tiles in `modules/control-center/`: `TogglesTile` (QuickToggles centred; six named, three per row or six icons by room), `SwitchTile` (wifi, bluetoothPower, micMute, gameMode; state and requests in `ControlToggles.qml`), `BrightnessTile` (only with a backlight; followed only while shown), `BatteryTile` (only with a battery), `SettingsTile` (six sections and All), `SettingsAppsTile` (icons, the hovered one named in the header); the sound tile's sliders view lets the devices be chosen (DevicePicker); sound, network and Bluetooth tiles name their backend. New Control layout (toggles, sound, network, Bluetooth, brightness, battery, settings, settings applications, power); `ControlView.qml` removed. Nested capture with every fake; no warnings in the log; qmllint and unit tests pass.
- Step 10 (2026-12-15): `PageEditor.qml` behind a "Page" button in edit mode: name (saved after a 600 ms pause or Enter; empty keeps the built-in name), icon grid of mao-shell's icons, move up/down, new page (shown at once), delete own pages (a second click within 4 s confirms); an empty page says how to fill it. The panel's sidebar and views are matched by name (ScriptModel), so renaming keeps the view being edited. Nested capture of an own page added through IPC (sidebar with its name and icon, empty-page hint). Editing by hand not yet exercised: user check.
- Step 10 fix (2026-12-15, f188a05): the editor's changes were refused by ConfigService ("expects array, got object": a list through a `var` signal argument arrives as a list object); now copied to plain JSON first. User check in the nested session: creating, renaming, icon, moving and deleting pages work.
- Step 11 (2026-12-15): COMPONENT_SPECS §21.3 (pages), §21.4 (header per page), §21.5 (the Control page); DESIGN_PATTERNS dashboard and control tiles entries; CHANGELOG.

## P5-027 — Focus Left on Controls After a Click

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** none

**Description:**

User request (2026-12-15): after clicking a button, a segmented choice or a slider (or the minus and plus of a number), the control keeps looking selected, with its focus ring or highlight, even after clicking elsewhere, which looks ugly. The visible focus should stay for keyboard navigation (§8.8) but not remain after a mouse click, and clicking outside should clear it.

**Acceptance criteria:**

- [x] A control clicked with the mouse does not stay highlighted once the pointer leaves it or the user clicks elsewhere.
- [x] Keyboard focus is still visible when moving with Tab and the arrow keys.

**Validation:**

- Nested captures before and after a click and with keyboard navigation; user check.

**Evidence:** 2eeec92: `FocusService` (`qs.services.focus`) and one `FocusWatch` per window; `FocusRing` and the other focus highlights follow `FocusService.keyboard`, text inputs keep theirs (`always`). Unit tests `tst_focusLogic`; `check.sh` 81/81; nested run without QML errors; user checked clicks and keyboard navigation in the nested session (2026-12-16).

## P5-028 — Appearance Tiles for the Dashboard

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P5-013, P5-015, P5-024

**Description:**

User request (2026-12-18): settings of Settings → Appearance as dashboard tiles, chosen by the user: the visual profile (Minimal, Glass, Balanced, Compact, Custom shown when in use), the size (interface scale and text size, 75/100/120/140 %) and accessibility (high contrast, reduced motion, animations). They change the same settings as the Settings window, through SettingsService.

**Steps:**

1. Profile tile: the profiles as segments or cards (sizes 2×1, 4×1, 2×2), the current one marked.
2. Size tile: the two scales as segments (2×1, 2×2).
3. Accessibility tile: three toggles (1×1 one toggle chosen with the gear, 2×1, 2×2).
4. dashboardLogic types, GeneralView, texts, unit test of the types; nested check; user check.

**Acceptance criteria:**

- [x] The three tiles can be added to any page, change the settings at once and show their current values when changed elsewhere.

**Validation:**

- Unit tests; nested session; user check.

**Evidence:**

- Steps 1-4 (2026-12-18): `TileChoice.qml` (exclusive choice as chips filling the tile, selected filled with a dot and bold, keyboard and accessible names); `ProfileTile.qml` (`profile`: 2×1, 4×1, 2×2; Custom offered only while in use), `ScaleTile.qml` (`scale`: 2×2, 4×1; both scales at 75/100/120/140 %), `AccessibilityTile.qml` (`accessibility`: 2×1 icons, 2×2 with names, 1×1 the switch chosen with the gear); all through `SettingsService.value`/`apply`, as Settings. `dashboardLogic` types and option, GeneralView, texts in English and Spanish, `tst_dashboardLogic` updated. Full `check.sh` 81 passed; nested session with the tiles on the General page, no QML errors. User check in the nested session (2026-12-18: "está todo genial"); COMPONENT_SPECS §21.4 and CHANGELOG updated. P5-028 COMPLETED.

## P5-029 — Keyboard Layouts: Choice With a Drawing

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P5-024

**Description:**

User request (2026-12-18): choose the keyboard layouts in Settings (Spanish, English US/UK, French, German…), with a drawing of the keyboard of each one to see where each key is, then switch among them as today (bar widget, dashboard tile). User decision (2026-12-18): mao-shell applies them itself with `hyprctl keyword input:kb_layout` (and `kb_variant`) at start and on each change; the user's Hyprland files are not changed, and while mao-shell runs its choice wins over the `kb_layout` of hyprland.conf. Empty choice (default): mao-shell applies nothing and Hyprland's own layouts stay.

**Steps:**

1. Inspection: the layouts and variants Hyprland/xkb offer (`/usr/share/X11/xkb/rules/evdev.lst`, 100 layouts here), how `hyprctl keyword input:kb_layout` behaves with several layouts and with the user's devices, and how to return to Hyprland's own value.
2. `keyboard.layouts` ([{ layout, variant }], ordered) in the configuration; KeyboardLayoutService applies it (argument list, no shell), keeps the current layout when possible, reports failures; nothing applied when empty.
3. Drawing: a keyboard component (ISO and ANSI shapes) with the key labels of a built-in set of common layouts (es, us, gb, fr, de, it, pt, latam); layouts without a drawing show their name only.
4. Settings → Keyboard (or Desktop → Keyboard): the chosen layouts in order (add from a searchable list, remove, move), the drawing of the one pointed at or selected; applied at once.
5. Docs (COMPONENT_SPECS keyboard section, DESIGN_PATTERNS, CHANGELOG); nested check with Hyprland's own input in the nested session; user check.

**Acceptance criteria:**

- [x] Layouts can be added, removed and ordered in Settings, each with its name and, for the common ones, a drawing.
- [x] The choice is applied at start and at once on change, without editing the user's Hyprland files; the bar widget and tile switch among them.
- [x] Development runs apply layouts only in the nested Hyprland.

**Validation:**

- Unit tests (layout list, arguments, drawing data); integration test with a fake hyprctl; nested session; user check.

**Evidence:**

- Step 1 (2026-12-18): Hyprland 0.57.2 with the user's Lua configuration (`configs/input.lua`, `kb_layout = "es"`): `hyprctl keyword` answers "unknown request"; `hyprctl eval 'hl.config({ input = { kb_layout = "es,us,fr", kb_variant = ",," } })'` works (nested Hyprland only), the active layout goes back to the first, an unknown code falls back to `us` silently (so codes are checked against xkb's list), `getoption -j` gives the values to keep; evdev.lst has 100 layouts and 503 variants; xkb keeps four groups.
- Steps 2-4 (2026-12-18, ffd4c22): `keyboard.layouts` (default []); KeyboardLayoutService applies the valid, known ones (first four) with `hyprctl eval` (`keyword` fallback), keeps Hyprland's own values once per instance in `$XDG_RUNTIME_DIR/mao-shell/keyboard-<instance>.json` (0600) and puts them back for an empty list, keeps the active layout when still chosen; loaded at start by shell.qml so the choice applies without the widget. Settings → Keyboard: `KeyboardPicker.qml` (order, remove, search of the 601 layouts and variants, up to four) and `KeyboardDrawing.qml` with `keyboardDrawings.js` (ISO/ANSI, es, us, gb, fr, de, it, pt, latam). Tests: `tst_keyboardLogic` (catalog, search, checks, commands), `tst_keyboardDrawings` (every row 15 widths), `keyboard-layouts.sh` (fake hyprctl). Full `check.sh` 83 passed. Nested: es,us,fr applied to the nested Hyprland, the user's own `kb_layout` still `es`, `input.lua` untouched. Waiting for step 5 docs and the user's check.
- User request (2026-12-18): the keyboard widget opens a panel with one button per layout (`KeyboardCard.qml`, `KeyboardLayoutService.select(n)`, IPC `keyboard select`), right click pins it; the dashboard tile's chips switch too (5cb7beb, 9c59741). `keyboard-layouts.sh` section "select". User check in the nested session (2026-12-18: "perfecto todo bien"). Step 5: COMPONENT_SPECS §9.3 additional widgets, DESIGN_PATTERNS keyboard entry, CHANGELOG. P5-029 COMPLETED.

## P5-030 — Hyprland Look From Settings

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P5-029 (the same way of applying), P5-014

**Description:**

User request (2026-12-19): change from Settings the gaps between windows, the border size and the rounding of Hyprland, and check that the window borders follow the palette chosen in mao-shell. Agreed approach (2026-12-19), the same as the keyboard layouts (P5-029): mao-shell applies them live with `hyprctl eval` at start and on each change, without editing the user's Hyprland files; Hyprland's own values are kept and come back when a setting is left empty (default: empty, mao-shell applies nothing).

Known (read-only inspection, 2026-12-19): the user's `~/.config/hypr/theme/theme.lua` reads `~/.config/hypr/wallust/wallust-hyprland.conf` (their own Wallust `hypr` template) with `io.open`: active border `color3`, inactive `color0`; `gaps_in = 2`, `gaps_out = 4`, `border_size = 1`. mao-shell applies palettes with `wallust cs`, which rewrites that file, so the borders should follow; whether Hyprland picks it up without a reload is not verified. Editing shortcuts is not part of this task (it needs the user's configuration: Unphased Backlog).

User decisions (2026-12-22): mao-shell paints the borders itself with `hyprctl eval` on each palette change, behind a setting "Borders in the palette's colours" (off by default), with the colours the user's `theme.lua` uses today (active `color3`, inactive `color0` of the Wallust palette); off puts Hyprland's own back. The values are numbers in pixels, each with "Hyprland's own" (empty), showing Hyprland's current value. A new Settings section "Windows" in the Desktop group.

**Steps:**

1. Inspection in the nested Hyprland: `getoption` and `hl.config({ general = { gaps_in, gaps_out, border_size }, decoration = { rounding } })` through `hyprctl eval`; whether the borders change after `wallust cs` without a reload, and if not, the least intrusive way to refresh them (to be agreed before touching anything of the user's).
2. Configuration (`windows.gapsIn`, `gapsOut`, `borderSize`, `rounding`, -1 = Hyprland's own; `windows.paletteBorders`) and a service that applies them, keeps Hyprland's values once per instance and puts them back; development runs only touch the nested Hyprland. Unit tests and an integration test with a fake hyprctl.
3. Settings → a Hyprland or Windows section with the values (and "Hyprland's own").
4. Docs (COMPONENT_SPECS, DESIGN_PATTERNS, CHANGELOG); nested check; user check.

**Acceptance criteria:**

- [x] Gaps, border size and rounding changed from Settings and applied live, without editing the user's Hyprland files; empty puts Hyprland's own back.
- [x] Borders follow the palette chosen in mao-shell (verified), or the limitation and its fix are agreed with the user.

**Validation:**

- Unit and integration tests (fake hyprctl); nested session; user check.

**Evidence:**

- Step 1 (2026-12-22): in the nested Hyprland, `hyprctl -j getoption general:gaps_in|gaps_out|border_size|decoration:rounding` reads them (gaps as CSS `"4 4 4 4"`, the others as `int`) and `hyprctl eval 'hl.config({ general = { gaps_in, gaps_out, border_size }, decoration = { rounding } })'` changes them at once (checked with getoption, then put back). Borders, read only in the user's session: `theme.lua` reads `wallust-hyprland.conf` with `io.open` only when the configuration loads; Wallust's `hypr` template and mao-shell's own palette are written together (same time stamp), so the file follows the palette, but Hyprland only takes it at its next configuration reload. A `hyprctl reload` would also undo what mao-shell applies live (keyboard layouts, these values), so it is not the fix.
- Steps 2-3 (2026-12-22): `services/hyprland/WindowLookService.qml` and `windowLookLogic.js` (only `hyprctl eval`: a hyprland.conf configuration is reported as `lua`, not handled); `ThemeService.appliedPalette`; Settings → Windows (Desktop group, new `windows` icon) with number fields marked `own` (an empty field showing Hyprland's value and a "Hyprland" button). Unit `tst_windowLookLogic.qml`; integration `window-look.sh` (fake hyprctl). Nested Hyprland: values and palette borders applied, a palette file change repainted the borders at once, `hyprctl reload` applied them again; the user's session unchanged (gaps 2, rounding 8). Full `scripts/check.sh`: 93 passed, 0 failed.
- Commits 4effc74 (service), ed29a31 (Settings → Windows). User check in the nested session (2026-12-22): approved. Docs: `COMPONENT_SPECS.md` §8.4 (window look of Hyprland), `DESIGN_PATTERNS.md` (window look), `CHANGELOG.md`.

## P5-031 — Hyprland Settings and Displays From Settings

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P5-030, P5-016 (the same way of applying live and importing)

**Description:**

Split from P5-016 by the user (2026-12-22): Hyprland's global settings in mao-shell, with the user's current values (their `.lua` files of arch-dotfiles) as mao-shell's defaults, applied live with `hyprctl eval` like the window look (P5-030), and an "Import" that reads a Lua file chosen in a file dialog (never changed) and replaces mao-shell's values with those found (user decisions 2026-12-22). Categories: decoration, general and groups, animations, input, and every other setting Hyprland offers. The Lua sandbox reader also records `hl.config` (and `hl.monitor`) calls.

Displays, added by the user (2026-12-22): a Settings section for each connected monitor with the resolutions and refresh rates it offers (Hyprland's `availableModes`), scale and position, applied live; the user's `monitors.lua` values importable. A change of mode is applied and asked to be kept; without an answer it goes back by itself after 15 seconds (agreed 2026-12-22), so a wrong mode never leaves the screen black.

Order agreed with the user (2026-12-22): displays first, then the settings touched most, then the import, then every other option in an advanced list with a search.

Known (read-only inspection of the user's session, Hyprland 0.57.2, 2026-12-22):

- `hyprctl -j monitors all` gives each monitor's name, description, size, refresh rate, position, scale, transform, `disabled`, `vrr` and `availableModes` (`"3440x1440@60.00Hz"`; 19 on the user's HDMI-A-1, one monitor connected). Hyprland's Lua stubs (`/usr/share/hypr/stubs/hl.meta.lua`) list `hl.monitor({ output, mode, position, scale, transform, disabled, mirror, vrr, ... })`. The user's `monitors.lua` names the monitor by output and by `desc:<description>` (steadier behind their KVM).
- `hyprctl -j descriptions` lists all 407 options with name, description, default, current value, minimum, maximum and, for 36 of them, the named choices, so the advanced list and its checks come from Hyprland itself. The descriptions are in English only, and the kind (colour, gradient, text) has to be told from the value.
- The user's values are in `hyprland.lua` (dwindle, master, misc, xwayland, layers), `theme/theme.lua` (general, group, decoration), `configs/input.lua` (`hl.config`, one `hl.gesture`, one `hl.device`) and `configs/animations.lua` (4 `hl.curve`, 8 `hl.animation`).

Checked in a nested Hyprland (2026-12-22): `hl.monitor`, `hl.curve` and `hl.animation` through `hyprctl eval` apply at once and a configuration reload drops them. A mode the output does not offer crashed Hyprland (a headless output, `99999x1`), so only modes of `availableModes` are ever sent. A scale that does not divide the mode into whole pixels is replaced by the nearest that does (1.37 became 1.33), so only those are offered. A monitor turned off with `disabled = true` did not come back with `disabled = false`. A nested monitor is a window and offers one mode, so real mode changes can only be checked in the user's session.

Design:

- One owner per option: gaps, border size, rounding and border colours stay with WindowLookService (P5-030) and the layouts with KeyboardLayoutService (P5-029); the new service and the advanced list leave them out and point to their section.
- Only values that differ from Hyprland's own are applied, each with "Hyprland" to go back to it, as in P5-030. Hyprland's values are kept before the first change and put back.
- Displays have no default: monitors depend on the hardware, so mao-shell applies nothing until the user keeps a change.
- The 15 seconds are counted outside the shell too: a separate process puts the old mode back unless it is told the change was kept, so it also goes back if mao-shell stops meanwhile.

**Steps:**

1. Displays service: `monitorLogic.js` (modes parsed and grouped by resolution, checks, the Lua built from checked values) and `MonitorService.qml` (reads the monitors, applies a change on trial, keeps it or puts it back; kept values in the configuration by description, applied at start, on connection and after `configreloaded`). Unit tests; integration test with a fake hyprctl, including the shell stopping during the trial.
2. Settings → Displays: a card per monitor with resolution, refresh rate, scale, position and rotation, and the "Keep this change?" question with its countdown on that monitor. Turning a monitor off is not offered (step 1: it could not be turned on again live). Nested check, then the user's check on the real monitor.
3. Hyprland settings service: `hyprlandOptionLogic.js` and `HyprlandOptionService.qml` (catalogue from `descriptions`, checks by kind and range, applied live, kept values), with animations and curves; the user's values as mao-shell's defaults. Unit and integration tests.
4. Settings: decoration (blur, shadow, opacity, dim), animations (each on/off, speed, curve, style), and mouse, touchpad and keyboard repeat.
5. Import: the sandbox reader also records `hl.config`, `hl.monitor`, `hl.animation` and `hl.curve`; the values found in the chosen file are listed and the chosen ones replace mao-shell's. `hl.gesture` and `hl.device` are listed as not importable.
6. Settings → advanced: every other option by category, with a search, its description and "Hyprland".
7. Docs (COMPONENT_SPECS, DESIGN_PATTERNS, CHANGELOG); user check.

**Acceptance criteria:**

- [x] Each connected monitor shows the resolutions and refresh rates it offers, and its mode, scale, position and rotation can be changed.
- [x] A display change that is not kept goes back by itself after 15 seconds, also if mao-shell stops meanwhile.
- [x] Decoration, animations and input are changed from Settings and applied at once; "Hyprland" puts its own value back.
- [x] Every other option Hyprland lists can be found and changed in the advanced list, or is shown as not editable with the reason.
- [x] Values are imported from a Lua file, which is only read.
- [x] No file of the user's Hyprland configuration is written; refused values never reach Hyprland.

**Validation:**

- Unit and integration tests (fake hyprctl, sample Lua files); nested session; mode change and automatic return on the user's real monitor, with the user present; user check.

**Evidence:**

- Step 1 (2026-12-22): `services/hyprland/monitorLogic.js` and `MonitorService.qml` (config `displays.monitors`, empty by default; a change on trial for 15 s, counted by a process outside the shell that starts before the change is applied; a token file decides with one `mv` whether it is kept or put back; kept settings applied at start, on connection and after `configreloaded`, at most 3 times a minute per monitor; `forget` puts back what the monitor had, noted per Hyprland instance in `$XDG_RUNTIME_DIR/mao-shell/monitors-<instance>.json`; IPC `displays status|list|refresh|tryChange|keep|goBack|forget`). Unit `tst_monitorLogic.qml`; integration `displays.sh` (fake hyprctl). Nested Hyprland with a virtual output: scale and rotation on trial and back by themselves, kept through a reload and a reconnection, forgotten, and back after the shell was killed during a trial; the user's session unchanged. Full `scripts/check.sh`, run in four parts: 99 passed, 0 failed. Not tested: a real change of resolution (step 2, with the user).
- Step 2 (2026-12-23): Settings → Displays (`modules/settings/DisplayEditor.qml`, field kind `displays`, new `monitor` icon): choices are a draft until "Apply"; the question with its countdown is a surface of its own on the monitor that changed (`modules/displays/`, "Go back" focused, Escape goes back). Nested Hyprland with a virtual output: the section and the question seen, a scale kept, another not kept and back by itself. User check on the real monitor and of the blur (2026-12-23): "desenfoque y pantalla funciona".
- Found on the way (user report 2026-12-22): the blur behind the bars never showed in the user's session, because its layer rules were only in the nested configuration; `LayerBlurService` applies them live (integration `layer-blur.sh`; blur on and off compared on screen in a nested Hyprland without rules of its own). A system update (Qt 6.12.1, ShellCheck 0.12) broke four checks on unchanged code, adapted: `check.sh` gives qmllint a `Quickshell.Hyprland` module it can follow, `close_test.sh` reads the environment without a pipe, `tst_settingsLogic.qml` takes lists from signals as arrays too, and `bluetooth-service.sh` no longer depends on the order of JSON keys. All checks pass (2026-12-23, run in parts); `audio-service` and `theme-service` failed when several shells started at once (a Quickshell path link, `checkupdates`) and passed run alone.
- Step 3 (2026-12-23): `services/hyprland/hyprlandOptionLogic.js` and `HyprlandOptionService.qml` (config `hyprland.options|animations|curves`, by default the user's values from their `.lua` files, without the shadow colour, which their theme takes from Wallust; the kind of each option is read from `getoption`; Hyprland's own values kept in `$XDG_RUNTIME_DIR/mao-shell/hyprland-<instance>.json` before the first change and put back for what is taken out; options owned by Windows and Keyboard, and unsafe ones such as `debug:*` and `render:*`, left out; IPC `hyprlandOptions status|refresh`). Every option outside `debug`, `render`, `opengl`, `experimental` and `quirks`, except texts, was changed and read back in a nested Hyprland. Unit `tst_hyprlandOptionLogic.qml`; integration `hyprland-options.sh`. Nested: the 35 options and 8 animations applied, a refused value reported while the others applied, values put back, applied again after a reload. Limits: an animation that inherited its values gets a copy of them when put back, until the next reload; an unset `input:accel_profile` goes back to "adaptive"; ranges and choices are checked by Hyprland until Settings has the catalogue (step 4).
- Found in step 3, fixed in step 4: CommandRunner refuses arguments over 4096 characters, so window rules (P5-016), sent in one call, stopped being applied from roughly 25 rules; they go in several evals now (`monitorLogic.evalCommand`; unit test with 100 rules).
- Step 4 (2026-12-23): Settings → Effects (opacity, blur, shadow, dimming, animations) and Settings → Mouse and keys (pointer, touchpad, key repeat): fields with `option`, read and changed through `HyprlandOptionService` (`watch`, `value`, `set`, `reset`; IPC `set|reset`), each with "Hyprland"; `modules/settings/AnimationEditor.qml` for the animations (duration, curve with its drawing, style). Texts in English and Spanish. Unit and integration tests extended. Nested captures of both sections and of an opened animation; an option set and another put back over IPC, read back with `getoption`. Not checked: clicking the controls with a real pointer. Curves are chosen, not edited. Pending: the user's check.
- After step 4 (user, 2026-12-23): Hyprland's animations moved from Effects to Settings → Animations, block "Windows (Hyprland)". Also, outside this task (P5-011): the bottom bar's wave ran behind a panel open at the bottom of a side bar and broke its corner; it ends at the panel now (`waveLogic.sideSpan`, unit test; nested captures before and after with simulated sound). A bright line beside the wave while a panel moved (user, same day): the frame and the wave are two surfaces, shown a frame apart; they overlap while the regions move (`waveLogic.overlapped`, unit test). Nested bursts over a light background: the gap 27 times in 80 captures before, none in 160 after.
- User check (2026-12-24): Hyprland's animations in Settings → Animations and the wave beside the panels, fine.
- Step 5 (2026-12-24): Settings → Import from Hyprland (`modules/settings/HyprlandImport.qml`; `HyprlandImportService.qml`, `hyprlandImportLogic.js`): the options, animations, curves and monitors of a `.lua` file, each with the value Hyprland has now, chosen one by one or all; an animation brings its curve; gaps, border size and rounding go to Windows; a display goes on MonitorService's trial. Not importable, listed with the reason: border colours, keyboard layout, unsafe or unknown options, gestures, per-device settings, displays without a resolution. The sandbox reader (`luaConfigReader.lua`, before `windowRuleReader.lua`) and its file dialog (`LuaConfigReader.qml`) are shared with the window rules. Colours a file takes from another one are marked, as the sandbox opens no files, and "Choose all" leaves them out. Unit `tst_hyprlandImportLogic.qml`; integration `hyprland-import.sh`. Nested Hyprland with a sample file: the section seen, three settings imported and read back with `getoption`. Not checked: clicking the buttons with a real pointer. Pending: the user's check.
- Step 6 (2026-12-24): Settings → Advanced Hyprland (`modules/settings/HyprlandAdvanced.qml`, `hyprlandCatalogLogic.js`, `HyprlandOptionService` `catalog`, `kind`, `readCatalog`; IPC `hyprlandOptions readCatalog|find`): the 407 options by category, those mao-shell changes, or found by words. Unit `tst_hyprlandCatalogLogic.qml`; `hyprland-options.sh` extended. Nested Hyprland: a category, a search and the changed ones seen; a colour set and put back, read with `getoption`; the 350 options open to change, those with a field of their own included, shown as text or control and read back the same. Two cannot be changed (`group:groupbar:font_weight_*`: `getoption` does not give their value). Not checked: the controls with a real pointer and keyboard.
- Step 7 (2026-12-24): COMPONENT_SPECS §8.5, DESIGN_PATTERNS and CHANGELOG. Pending: the user's check of steps 5 and 6.
- User check (2026-12-24): fine ("vale todo bien").
- Found meanwhile (2026-12-24): any change of the configuration sent the window rules, Hyprland's settings and the window look to Hyprland again; now only when they differ (`window-rules.sh` extended).

## P5-032 — Animated Wallpapers From Wallpaper Engine

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P4-018, P5-014

**Description:**

Requested by the user on 2026-12-24, before P5-031's import: the wallpapers of their Wallpaper Engine library, animated, with the installed `linux-wallpaperengine`, always without sound (`COMPONENT_SPECS.md` §20.6).

**Acceptance criteria:**

- [x] The selector lists the library with previews and names; unsupported ones are marked and refused.
- [x] An applied one is animated on every monitor, comes back at start and is turned off by a normal image.
- [x] No sound at all.
- [x] The palette follows it.
- [x] Paused with a full-screen window and while locked.
- [x] Frames per second, mouse and depth effect in Settings.
- [x] User check in their session.

**Validation:**

- Unit and integration tests (fake program); nested session with the real program; user check.

**Evidence:**

- 2026-12-24: `tst_engineLogic.qml` and `engine-service.sh` (silent, two slots, failures and restarts, pause while locked, ended with a killed shell, restored at start, back when a normal image fails). Nested Hyprland, real program and library (78 wallpapers): on screen in 1.6 s, colours 1.3 s later the first time (10.7 s before Wallust got a reduced copy); a scene used 20 ticks of processor in 1.5 s, 7 with a full-screen window; a video opened no audio stream, and with `--silent` alone its stream was all zeros. An audio-reactive scene listens to the system's sound with `--silent`. Not checked: several real monitors, and the lock pause with the real program inside the lock screen (freezing and resuming it was, outside).
- User report (2026-12-24): several wallpapers incomplete. The whole library drawn in a nested session: in 49 of 76, 308 parts (particles) were missing, linux-wallpaperengine issue 761; with the corrected effects, 4 parts in 4. Still wrong for other reasons of the program: Pixel City (white), Limsa Lominsa (pieces), Ender Jellyfish Swarm (no jellyfish), Black and White Firewatch (square moon), Cyberpunk Girl 2.0 (black) and Media Player 3395777145 (crashes).
- User decisions (2026-12-24): those six marked "Not supported" and out of the random choice; the library found by itself in Steam, with the folder in Settings as an override. Integration test with a library on another disk, and with the folder of Wallpaper Engine or of the Steam library set by hand. The Flatpak and Snap homes are not checked with a real Steam.
- User check (2026-12-24): asked about the movement after unlocking and a fullscreen game, "vale todo bien" (the menu of one game aside, see P5-021).

## P5-033 — Digital Wellbeing Subpanel in the General Dashboard

- **Status:** COMPLETED
- **Priority:** LOW
- **Dependencies:** P5-020, P5-024

**Description:**

Requested by the user on 2026-12-24: digital wellbeing should have a subpanel in the general dashboard. Its tile (`modules/dashboard/WellbeingTile.qml`) shows the ring and legend but, unlike those of audio or Bluetooth, a click opened Settings → Statistics. The click opens a `wellbeing` subpanel (`PanelService.openSubpanel`, `Dashboard.qml` `subpanels`) with the content of the bar widget's panel, reused rather than copied. It also has a choice of this session, 7 days or 30 days (agreed 2026-12-24).

**Acceptance criteria:**

- [x] A click or Enter on the wellbeing tile opens its subpanel beside the dashboard, in every tile size.
- [x] It shows the same data as the bar widget's panel, from `UsageService`, and says so when the statistics are off.
- [x] Escape goes back, as with the other subpanels.

**Validation:**

- Unit and integration checks; nested captures; user check.

**Evidence:**

- 2026-12-24: nested session with sample data: the subpanel opened from the general dashboard with the session, 7 days and 30 days, each with its ring, legend and heading (138 h shown whole). With the statistics off it says so, and going back closes it. Opened by IPC; the click and Enter on the tile wait for the user's check.
- User check (2026-12-24): fine.

## P5-034 — Installed Release for Daily Use

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P5-033

**Description:**

The user wants to live in mao-shell while it is developed (2026-12-24): their desktop runs a release, easy to update, and the project's folder never changes it. A small part of Phase 8 brought forward.

**Acceptance criteria:**

- [x] A release is installed for the user from its tag, apart from the project's folder, without root.
- [x] One command updates it, keeping the settings (with a copy), and one goes back; a release that does not start goes back by itself.
- [x] It is started again if it ends by itself; if it cannot run, Waybar and Dunst come back.
- [x] `test_shell.sh` and `close_test.sh` change between the installed one and the project's.
- [x] No Hyprland file is changed by the scripts.

**Evidence:** `scripts/install.sh`, `update.sh`, `uninstall.sh`, `mao-shell.sh`, `docs/INSTALL.md`; `tests/integration/release-install.sh` (isolated: its own git repository, `qs` and bars) covers install, update, a broken release, rollback, stop, the way back to the old bar and uninstall. Real Quickshell in a nested Hyprland: it starts, comes back after `kill -9`, restarts, stops, and ends with the session. Installed for the user from the tag `v0.5.0`.

Out of scope: a notice of new versions inside the shell (§35.8, Phase 8), and the user's Hyprland files, changed only with their authorization.

---

## P5-035 — Mao-Term as the Reference Terminal

- **Status:** VALIDATION
- **Priority:** MEDIUM
- **Dependencies:** P5-014, P5-034

**Description:**

After Phase 5, for 0.5.1 (user request 2026-12-24): the user's own terminal, Mao-Term, is the reference terminal and mao-shell controls its colours and fonts (`COMPONENT_SPECS.md` §8.9). The projects stay separate.

**Acceptance criteria:**

- [x] Mao-Term's open windows take the palette when the wallpaper changes, readable and with red, green and yellow recognisable.
- [x] Settings → Terminal: on or off, font, letter size and opacity; off gives Mao-Term its own look back, and its `config.toml` is never changed.
- [x] Terminal applications and updates open in Mao-Term when it accepts `-e`; an older one is passed over.
- [ ] The user has tried it in their real session.
- [x] Super+Q opens Mao-Term, with the user's authorization for the change in their Hyprland files.

**Evidence:** Mao-Term `92582b9` (local commit: `desktop.toml`, `follow_desktop`, `-e`, `--version`; its tests, clippy and fmt pass). `tst_terminalThemeLogic.qml`, `tests/integration/terminal-theme.sh`.

---

## P5-036 — Login Screen for SDDM

- **Status:** COMPLETED
- **Priority:** MEDIUM
- **Dependencies:** P5-017, P5-032, P5-034

**Description:**

After Phase 5 (user request 2026-12-25; from the backlog of ROADMAP §11): SDDM's login screen in keeping with mao-shell, with the composition of the user's present theme (login at the left, the wallpaper in view) and the desktop's background, a video when possible (`COMPONENT_SPECS.md` §30.4). Written from scratch: the present theme derives from a GPL one.

**Acceptance criteria:**

- [x] The theme shows the wallpaper or video, the login, session, layout and power actions, and loads in the real greeter.
- [x] Wallpaper, palette and video follow the desktop without root.
- [x] Installing and going back are one command each, shown before running, without changing SDDM's own files.
- [x] The user agrees with the look (third of three layouts, 2026-12-25; the power actions as large icons).
- [x] Installed with the user's authorization and tried at a real login (installed by the user 2026-12-26, again 2026-12-27 with the session as a small icon; they answered that it is fine).

---

## P5-037 — Look of the Boot Menu (rEFInd)

- **Status:** VALIDATION
- **Priority:** MEDIUM
- **Dependencies:** P5-036

**Description:**

After Phase 5 (user request 2026-12-24; from the backlog of ROADMAP §11): rEFInd's menu in keeping with the desktop and the login screen, applied with a button in Settings (`COMPONENT_SPECS.md` §30.5).

**Acceptance criteria:**

- [x] The user agrees with the look (first of two, 2026-12-28).
- [x] Settings shows a preview and the state, applies and goes back through a terminal that asks for the password.
- [x] Only the theme line and the entries' icons change in `refind.conf`, and going back gives the same file.
- [x] Without rEFInd, ImageMagick or a valid image nothing changes (low free space is checked too, not tried).
- [ ] Applied by the user and seen at a real start.

**Evidence:** `tst_bootThemeLogic.qml`, `tests/integration/boot-theme.sh`; applied and reverted on a copy of the user's rEFInd folder, identical afterwards.

---

## P5-021 — Phase 5 Review and Completion

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P5-001 to P5-020, P5-022 to P5-034

**Description:**

Verify the ROADMAP Phase 5 completion criteria and record the phase as complete.

**Acceptance criteria:**

- [x] All P5 tasks are completed with evidence.
- [x] ROADMAP Phase 5 completion criteria are verified one by one.
- [x] `check.sh --runtime` passes on a clean tree.

**Validation:**

- Clean validation run and review of all P5 evidence.

**Evidence:** Phase 5 completion report (2026-12-24; Quickshell 0.3.2, Qt 6.12.1, Hyprland 0.57.2).

- **Tasks:** the other 33 P5 tasks are `COMPLETED` with recorded evidence; it was reviewed, not executed again beyond the runs below. The user has used the shell in their real session for days ("yo llevo ya un par de dias testeando y bastante bien").
- **Clean validation run:** the release's files, before their commit: `check.sh` in five parallel parts, 113 passed, 0 failed (qmllint, shell checks, shaders, unit and 46 integration tests); `run-nested.sh --check 8 --hotplug --temp-config` passed. Before it, `network-service` failed at times: the test took a message of `checkupdates` for an error of the shell; its filter was corrected.
- **Completion criteria:**
  - *Visual profiles are consistent:* no fixed colours or font sizes in `modules/` and `components/` (searched); they come from ThemeService, which applies the profile (P5-013).
  - *Every section had its design pass, with the user's check:* P5-012.
  - *Theme changes propagate:* the palette and profile integration tests, and the user's daily wallpaper changes.
  - *Usable at every scale:* dashboard, wellbeing and Settings captured at 75, 100 (high contrast) and 140 %; two faults corrected.
  - *Reduced motion and accessibility:* durations come from ThemeService, except the power menu's 300 ms fade while locking, whose movement does stop with reduced motion.
  - *No unnecessary load:* about 1 % of a core at rest in the user's session with the animated wallpaper, 417 MB (Pss); opening the dashboard again and again does not add memory.
  - *Architecture:* only `Lock.qml` runs commands from a module, for its own captures.
- **Known and open:** the Kenshi menu and the one freeze of Manor Lords (below), and Hyprland's crash of 2026-12-24 09:01 (NVIDIA Xid 109, trigger unknown). None could be reproduced; they are watched in daily use.

**Known before the review:**

- User report (2026-12-24): with mao-shell running, the menu Kenshi shows before the game (mods, graphics) was hard to reach: the wallpaper covered it, and the user had to click the Steam icon again and again. It does not happen without mao-shell. Cause not known. The user's rule `kenshi-fullscreen` is not proven to be it: in a nested Hyprland with their rules and an XWayland window of the same class, the menu behaves the same with and without mao-shell. The animated wallpaper was not part of that comparison. Next: a recording of the window events while the user opens Kenshi. Their `windowrules.lua` was not changed.
- Manor Lords froze once (2026-12-24) with mao-shell running: its drawing thread was waiting for Steam's overlay process. Not reproduced: in three short tries afterwards (8 to 9 s each) it opened with the overlay off, with the overlay and no mao-shell, and with both. That one time a nested test window was open on the same workspace. Watch for it in daily use.
- Found in the review (2026-12-24): the text of the dashboard's header left it at the top and bottom at every scale tested; the period choice of the wellbeing panel left its card at 140 %; Settings → Appearance asked for a text that does not exist once the palettes are ready; `check.sh --runtime` ran with the user's own configuration and failed with Arch's notice that Quickshell was built against an older Qt. Corrected; checked in a nested session at 75, 100 (high contrast) and 140 %. Full suite in five parts: 107 passed, 0 failed; `run-nested.sh --check 8 --hotplug --temp-config`: passed.
- Memory in a nested session: 613 MB (Pss) after 4 dashboard openings and 606 MB after 18, so opening it does not add up. The user's session, after 38 minutes: 417 MB, and 1 % of a core over 20 s.

---

## P7-001 — Disk Cleanup

- **Status:** VALIDATION
- **Priority:** MEDIUM
- **Dependencies:** None

**Description:**

`COMPONENT_SPECS.md` §42, brought forward from Phase 7 (user decision 2026-12-28); the rest of that phase stays unplanned. In steps:

1. What can be freed: `scripts/cleanup.sh` (also `mao-shell cleanup`) and `CleanupService`, for the levels safe and deep.
2. The cleanup in the dashboard: the categories, their selection and the map of squares, with the user's agreement on the look.
3. The dashboard tile and the bar widget, and the history.
4. Large files, chosen by hand, to the trash.

**Acceptance criteria:**

- [x] Only listed places are measured and removed, never those of a running application, and links are not followed.
- [x] Nothing is removed without a selection and a confirmation; the system's only in a terminal, which asks for the password.
- [x] The freed space is measured, and each cleanup is recorded.
- [x] The content of each category can be seen before it is removed.
- [ ] The map shows the disk, lights up what is pointed at and empties while cleaning; without animation with reduced motion.
- [x] Dashboard tile, bar widget and history.
- [x] Large files are listed, never preselected, and go to the trash.
- [x] The user has cleaned their own disk with it (2026-12-30: old and orphaned packages, 20.8 GB by the history).

**Validation:** `tst_cleanupLogic.qml`, `tests/integration/cleanup.sh`; nested session for the interface.

**Notes:** Step 2 (2026-12-30): the first of two looks (user decision 2026-12-28), with the palette's colours: subpanel `cleanup` with the map, the categories and what each contains, and its dashboard tile (part of step 3). Seen in captures without a window, on a made-up disk; the user liked it in their session the same day. Step 3 (2026-12-30): bar widget `cleanup`, whose panel is a module panel so that it keeps open under its confirmation; it opens by hovering and has a drive icon (user requests), and the user liked it in their session. Step 4 (2026-12-30): the large files and the history, at the end of the panel; tried by the user the same day ("ha funcionado y se ve bastante bien todo"). Left: seeing the map empty, which needs a category without a password. Fixed on the way: the map drew the new sizes with the old size of a square, millions of them. Step 1 measured the user's disk in about 1 s (2026-12-28); nothing of theirs was removed. Not covered yet: temporary files, and caches of applications outside the list (deleting all of `~/.cache` could remove data that is not made again).

---

# 12.1 Next Phase — P6: mao Assistant

**Objective:** an assistant one writes or talks to, that can use the shell (`ROADMAP.md` Phase 6, `COMPONENT_SPECS.md` §27).

**Phase status:** IN PROGRESS (planned and started 2026-12-30).

**Decisions (user, 2026-12-30):**

- Backend: DeepSeek's API with its Flash model first; a private one on the user's machine (Ollama, LM Studio) must stay possible.
- Text and voice, to choose from. Speech to text on the machine, with Whisper.
- It should be able to use almost everything the shell does (open programs, calculator, wallpaper, music in Spotify) and more of the system later.

**Planning inputs** (2026-12-30, read-only):

- DeepSeek's documentation gives the model `deepseek-flash` and the address `https://api.deepseek.com`, with tools and streaming in the format of OpenAI's chat completions. Ollama has the same format at `http://localhost:11434/v1`. LM Studio's was not confirmed. One adapter with address, model and key should do for all; to be tested with each.
- Installed: `curl`, `secret-tool` with KWallet's secret service, `pw-record`, `ffmpeg`. Not installed: Ollama, LM Studio, `whisper-cpp` (in Arch's `extra`, 1.9.5). Three microphones.
- Graphics card with 8 GB, shared with games. The speed and memory of Whisper on it were not measured, nor whether Arch's package uses the card.
- 52 files with IPC functions: the services the tools need mostly exist.
- Spotify: MPRIS plays, pauses and opens an address, but does not search by name. Spotify's own search needs an application of the user's with a Premium account.

**Principles for this phase:**

- The tools are a fixed list that calls the services. The model never writes a command that is run as it comes.
- What the model and the tools' results say is untrusted: arguments are checked, and a text read from a file or a window gives no permission.
- The key goes to the secret service, or to a private file when there is none, never to the configuration, the logs or a command's arguments. Conversations are not logged.
- What leaves the machine is shown: with a remote backend, the message and the results of the tools it uses. The clipboard, notifications and the content of files are never sent by themselves.

**Task order:** P6-001 → P6-002 → P6-003 → P6-004 → P6-005 → P6-008 → P6-006 → P6-007. P6-009 (passwords) comes after the chat panel (user decision, 2026-12-30); its exact place is agreed when P6-002 ends.

**Decisions (user, 2026-12-30, later the same day):**

- It also answers aloud. The user wants to make the voice as a small project of their own, so the speech engine must be replaceable.
- Opening and closing programs runs without asking ("cierrame spotify y que lo haga"). Deleting is not among its tools.
- The user has Spotify Premium.

## P6-001 — Connection With the Model

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** None

**Description:**

`AssistantService` and one adapter for the chat completions format: address, model, key in the secret service, answer as it is written, stop, and clear errors (no key, no network, no credit, model missing).

**Acceptance criteria:**

- [x] DeepSeek answers, and so does a stand-in server with the same format; changing between them is a setting.
- [x] The key is never in the configuration, the logs or the arguments of a process.
- [x] Stop ends the request; without a backend the rest of the shell is unaffected.

**Validation:** unit tests; integration with a stand-in server; one real run with the user's key.

**Notes:** Written on 2026-12-30: `AssistantService`, `scripts/assistant.sh`, Settings → Assistant and IPC `assistant`; tested with stand-ins for the server and the keyring. Found on the way: Quickshell 0.3.2 gives an empty line of a command together with the next one, corrected in `CommandRunner`. The user's first try (same day) failed: no keyring runs in their session (KWallet was never set up), the key was not saved and Settings did not say it. Since then it goes to a private file, and a failure is shown. The user confirmed a real answer from DeepSeek with their key on 2026-12-30.

## P6-002 — Conversation Panel

- **Status:** COMPLETED
- **Priority:** HIGH
- **Dependencies:** P6-001

**Description:**

Lateral panel (§27.3) with text input, Markdown and code, the conversations kept on the machine, bar widget and shortcut. Its look is agreed with the user first. The assistant has an animated mascot (user request, 2026-12-30: ASCII or something more elaborate) that the user can choose, shows what it is doing (calm, listening, thinking, speaking, asleep) and follows the palette.

**Acceptance criteria:**

- [x] Works with the keyboard alone and follows the theme.
- [x] The mascot can be changed or turned off, is still with reduced motion, and does not animate while the panel is closed.
- [x] Conversations are kept, can be deleted, and can be not kept at all.

**Validation:** unit and integration tests; captures; the user's check.

**Notes:** Written on 2026-12-30 after the user chose the look (oni, robot and droid without a hat; the whole panel is the screen; red). Unit and integration tests pass; captured offscreen and in a nested session, with stand-in answers. The user tried it the same day, with real answers from DeepSeek, and likes it; they have ideas to retouch it later. Not measured: the cost on the graphics card while it is open. The listening and music figures are drawn but wait for P6-005 and P6-008.

## P6-003 — Tools and Permissions

- **Status:** PENDING
- **Priority:** HIGH
- **Dependencies:** P6-001

**Description:**

The list of tools, their arguments checked, three levels (reads, reversible, sensitive) and each action shown as proposed, authorized or executed. First tools: open and close a program (without asking; closing asks the window to close, it does not kill it, so that a program can ask to save), calculator, timer, volume, wallpaper.

**Acceptance criteria:**

- [ ] There is no tool that deletes.
- [ ] A sensitive action never runs without the user's yes to that exact action.
- [ ] An unknown tool or a wrong argument is refused and told to the model.
- [ ] A limit of steps for each message, and stop between them.

**Validation:** unit tests with hostile answers; integration with the stand-in server.

## P6-004 — More Tools: Shell, Music and Files

- **Status:** PENDING
- **Priority:** HIGH
- **Dependencies:** P6-003

**Description:**

Palettes and profiles, windows, Do Not Disturb, network and Bluetooth, screenshots, settings, file search by name, and music. For Spotify, a song is found by its name with the Web API and an application of the user's (they have Premium).

**Acceptance criteria:**

- [ ] Each tool uses the service that already exists.
- [ ] Music asked for by name plays in Spotify, or it says why not.

**Validation:** integration tests with stand-ins; the user's check with Spotify.

## P6-005 — Voice

- **Status:** PENDING
- **Priority:** HIGH
- **Dependencies:** P6-002

**Description:**

Record from the chosen microphone with a button or shortcut, transcribe with Whisper on the machine, and send. Installing `whisper-cpp` and downloading a model need the user's authorization. Measure the models in Spanish first: time, memory and errors, also with a game open.

**Acceptance criteria:**

- [ ] Nothing is recorded without a visible sign; it can be cancelled.
- [ ] The audio does not leave the machine and is deleted after the transcription.
- [ ] Without Whisper, text works as before.

**Validation:** unit and integration tests with a recorded file; measurements; the user's check.

## P6-006 — Private Model on the Machine

- **Status:** PENDING
- **Priority:** MEDIUM
- **Dependencies:** P6-003

**Description:**

Ollama and LM Studio with the same adapter: found if they are running, their models listed. Which models use the tools well in 8 GB is measured.

**Acceptance criteria:**

- [ ] Choosing one means nothing is sent outside.
- [ ] Says so when the model cannot use tools.

**Validation:** stand-in server; a real run if the user installs one.

## P6-008 — Spoken Answers

- **Status:** PENDING
- **Priority:** MEDIUM
- **Dependencies:** P6-005

**Description:**

The assistant reads its answers aloud, when the user chooses it. The engine is a replaceable part (text in, audio out), so that the user's own voice project can be put in. The first engine is chosen when the task starts.

**Acceptance criteria:**

- [ ] Can be turned off, and stops at once with a key or when the user speaks.
- [ ] Another engine can be put in without changing the assistant.
- [ ] Code and addresses are not read letter by letter.

**Validation:** unit tests; stand-in engine; the user's check.

## P6-009 — Passwords in the Shell

- **Status:** PENDING
- **Priority:** MEDIUM
- **Dependencies:** P6-002

**Description:**

User idea and decision (2026-12-30): a central, encrypted place for passwords, for the user and for the applications, with KeePassXC as the engine and mao-shell as its face; mao-shell does no encryption of its own. A widget and panel (search, copy, generate, lock), a launcher mode, and KeePassXC as the desktop's secret service, where the assistant's key moves. KWallet was considered: it keeps applications' secrets, but is poor as a password manager.

First, with a made-up database: how much can be controlled without opening its window, and how it asks for permission. KeePassXC is not installed; installing it and changing the session's start need the user's authorization.

**Acceptance criteria:**

- [ ] A copied password leaves the clipboard after a few seconds and never enters the clipboard history.
- [ ] The master password is not kept by mao-shell, and no password is logged or passed as an argument.
- [ ] It locks with the screen.
- [ ] The assistant has no tool that reads passwords.

**Validation:** unit and integration tests with a made-up database; security review; the user's check.

## P6-007 — Phase 6 Review and Completion

- **Status:** PENDING
- **Priority:** HIGH
- **Dependencies:** P6-001 to P6-006, P6-008, P6-009

**Description:**

The completion criteria of `ROADMAP.md` Phase 6, with a security review of the tools, the key and what is sent.

**Acceptance criteria:**

- [ ] The criteria are met with evidence.

**Validation:** full suite, security review, the user's daily use.

---

# 13. Future Phase Planning

Future phases are intentionally not broken down into implementation tasks.

Their planning status will be updated when the project is ready to begin them.

| Phase | Name | Planning status |
|---|---|---|
| P6 | mao Assistant | IN PROGRESS (§12.1) |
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

# 14. Task Lifecycle and Agent Responsibilities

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