# mao-shell — Component Specifications

**Project:** mao-shell  
**Platform:** Arch Linux  
**Display server:** Wayland  
**Window manager/compositor:** Hyprland  
**Shell framework:** Quickshell  
**Primary language:** QML / JavaScript  
**Initial languages:** Spanish and English  
**Specification status:** Initial consolidated specification

---

# 1. Project Vision

## 1.1 Objective

mao-shell is a custom, modular desktop shell designed for Arch Linux, Wayland and Hyprland, built using Quickshell.

The objective is to create a distinctive desktop environment experience with its own visual identity, interaction model and collection of integrated tools.

mao-shell should not feel like a conventional desktop panel with a collection of unrelated widgets. It should behave as a coherent interactive layer surrounding the desktop.

The shell will include:

- Four interactive perimeter bars.
- Configurable widgets and contextual dashboards.
- A global application and system launcher.
- A general dashboard and Control Center.
- A wallpaper selector.
- A notification system.
- Media controls and audio visualization.
- System monitoring.
- A clipboard history manager.
- File and trash shortcuts.
- A configurable power menu.
- A custom desktop assistant interface.
- A system health and diagnostics module.
- A custom lock screen experience.
- Configuration, profiles and automation management.

The project must be developed incrementally, with a strong emphasis on modularity, reliability, maintainability and visual consistency.

## 1.2 Visual Philosophy

The visual identity of mao-shell is one of its most important aspects.

The design should combine:

- Minimalism in everyday use.
- Experimental and expressive compositions.
- Asymmetric layouts.
- Organic and elastic animations.
- Selective transparency and blur.
- Subtle but distinctive visual details.
- A consistent visual language across all modules.

The shell should feel different from conventional desktop shells.

Caelestia may be used as a visual reference and source of inspiration, but mao-shell must develop its own identity rather than copying another project.

### Design principles

1. Minimalist interaction: avoid unnecessary controls and information.
2. Expressive composition: use asymmetric arrangements and unconventional proportions.
3. Discreet perimeter: bars should not dominate the desktop.
4. Expressive panels: dashboards and extensions can be visually prominent.
5. Organic movement: use smooth, natural and moderately elastic animations.
6. Readability first: experimentation must never compromise usability.
7. Consistency: all modules must share the same visual language.

---

# 2. Development Philosophy and Scope

## 2.1 Incremental Development

mao-shell must be built in small, verifiable stages.

The project must not attempt to implement every module simultaneously.

Recommended development order:

1. Inspect the current system and installed Quickshell capabilities.
2. Establish the project structure and core architecture.
3. Implement the visual design system.
4. Build the four perimeter bars.
5. Implement the widget system and Desktop Edit Mode.
6. Implement shared panels and dashboard infrastructure.
7. Implement core system integrations.
8. Build the Launcher.
9. Add notifications, media, monitoring and other modules.
10. Add advanced settings, profiles and automation.
11. Implement mao Assistant frontend.
12. Add maintenance, diagnostics and installation workflows.
13. Integrate the custom lock screen.
14. Perform integration testing and gradual migration.

Each stage must be independently testable.

## 2.2 MVP Strategy

The first functional version should prioritize the shell foundation rather than every advanced integration.

The initial MVP should include:

- Core Quickshell architecture.
- Four perimeter bars.
- Basic widget framework.
- Visual design system and Wallust integration.
- Desktop Edit Mode.
- Basic Launcher.
- General dashboard.
- Control Center structure.
- Wallpaper selector.
- Core audio, network and Bluetooth integration where available.
- Basic notifications using existing infrastructure.
- Configuration persistence.
- Basic settings interface.

Advanced integrations, assistant backends, automation and extensive maintenance functionality can follow in later phases.

The architecture must anticipate future modules without requiring them to be implemented in the MVP.

## 2.3 Existing Desktop Environment

The existing desktop must remain operational throughout development.

- Do not automatically uninstall Waybar or Rofi.
- Do not disable existing components without explicit authorization.
- Development must be reversible.
- Production startup should only be enabled after successful testing.
- Avoid duplicate services and conflicting desktop components.

---

# 3. Platform and Technical Architecture

## 3.1 Target Environment

- Arch Linux.
- Wayland.
- Hyprland.
- Quickshell.

Do not assume that every optional service or package is installed.

The implementation must inspect the actual environment before selecting integration methods.

## 3.2 Technology

Initial implementation:

- QML for interface and components.
- JavaScript for application logic.
- Quickshell APIs for shell surfaces and system integration.
- Existing Linux services for hardware and desktop functionality.

Avoid introducing C++ unless a demonstrated limitation makes it necessary.

## 3.3 Architectural Separation

Keep the following responsibilities separate:

- Presentation.
- Business logic.
- Configuration.
- System integrations.
- Shared services.
- Module state.
- Diagnostics.

UI components should not directly contain complex system commands or integration logic.

Use shared services for operations that need to be consumed by multiple modules.

## 3.4 System Integration Principles

1. Inspect available services before implementation.
2. Reuse existing infrastructure.
3. Avoid running competing daemons.
4. Avoid duplicating system state.
5. Use real system information rather than simulated values.
6. Handle unavailable capabilities gracefully.
7. Keep integrations replaceable.
8. Verify Quickshell API availability before using an API.
9. Avoid assuming a specific hardware configuration.

## 3.5 Hyprland Integration

Hyprland manages normal application windows.

Quickshell manages mao-shell surfaces.

The shell must:

- Respect monitor geometry.
- Respect reserved screen areas.
- Handle active workspaces and windows.
- Register global shortcuts through Hyprland.
- Integrate safely with the existing Hyprland configuration.
- Avoid overwriting existing configuration.

Any Hyprland configuration changes must be shown to the user and explicitly authorized.

---

# 4. Project Structure

During development mao-shell runs directly from the repository. The installed releases, made by `install.sh`, are in `~/.local/share/mao-shell/` (§41).

The canonical repository structure is defined in `DESIGN_PATTERNS.md` §20. The product areas in this specification map to it as follows:

- Settings interface: `modules/settings/`.
- Hardware metrics and sensors: `services/system/`.
- Typography, spacing and animation timing: tokens in `services/theme/`, not in `components/`.
- Wallpapers: the user's configured directory, not the repository.
- Packages and system updates: `services/updates/`.
- Translation files: `translations/`, JSON (§34.9).
- Sounds: `assets/sounds/`, reserved; the format is pending (§31.1).

This structure may be extended when implementation requires additional separation.

Avoid creating unnecessary abstractions or excessively fragmented files.

---

# 5. Core Shell Architecture

## 5.1 Perimeter UI

mao-shell is built around four interactive perimeter bars:

- Top.
- Bottom.
- Left.
- Right.

These bars form a continuous visual frame around the desktop.

They are not collections of independent cards.

Widgets are integrated into the bar surface and can extend inward into the desktop when additional space is needed.

## 5.2 Bar Visibility

Each bar has an independent visibility setting:

- Always visible.
- Auto-hide.
- Hidden.

Auto-hide may leave a subtle indicator line to reveal the bar's position.

All four bars are enabled by default, even if no widgets are assigned.

## 5.3 Bar Dimensions

- Bar dimensions are fixed by design.
- The top bar may be slightly thicker than the other bars.
- Users cannot freely resize bar thickness.
- The bars adapt to resolution, scaling and orientation.
- Extended panels may adapt their dimensions independently.
- An always-visible bar keeps a space between itself and the windows, set in Settings → Bars (`bars.windowGap`, 11 px by default, on top of Hyprland's own gaps; user request 2026-12-15).

## 5.4 Reactive Cursor Behaviour

When the pointer approaches a bar:

- The bar may shift a few pixels toward the pointer.
- Elements may react subtly.
- Motion should feel organic and restrained.
- The bar returns smoothly to its resting position when the pointer moves away.

This behaviour must be configurable and respect reduced-motion settings.

User decisions (2026-12-06): on hover, one soft swelling of the frame follows the pointer along every bar and round the corners; every icon and character next to the pointer rises toward the desktop and grows a little, each on its own; it settles back when the pointer leaves. Settings → Animations sets how far the edge swells, how far icons rise and grow, and how wide it spreads, with sliders; with reduced motion nothing moves.

## 5.5 Multi-monitor Support

Every connected monitor receives its own four perimeter bars.

Default behaviour:

- Identical visual configuration across monitors.
- Synchronized system indicators.
- Same widget distribution.
- Monitor-specific workspace information.
- Monitor-specific active-window information.
- Automatic adaptation when monitors connect or disconnect.

Respect each monitor's:

- Resolution.
- Orientation.
- Scaling.
- Fractional scaling.

### Optional independent monitor configuration

The architecture should support independent widget layouts per monitor in the future.

This is optional and not required for the MVP.

Default behaviour remains synchronized.

---

# 6. Widget Framework and Desktop Edit Mode

## 6.1 Widget Framework

Widgets are modular components that can be assigned to any perimeter bar.

The framework must support:

- Enable and disable.
- Reordering.
- Moving between bars.
- Drag-and-drop.
- Configurable spacing.
- Reasonable widget sizing.
- Widget-specific settings.
- Automatic persistence.

Widgets must not be implemented as isolated applications.

## 6.2 Default Distribution

Provide a sensible default widget arrangement.

The user should be able to modify it without editing QML files.

## 6.3 Desktop Edit Mode

Desktop Edit Mode allows the user to configure the shell visually.

When enabled:

- Widgets display editing controls.
- Widgets can be moved.
- Widgets can be resized within allowed limits.
- Widgets can be added or removed.
- Bars can be hidden or shown.
- Widget-specific settings become accessible.

When disabled:

- Editing controls disappear.
- The desktop returns to its clean appearance.

Implementation (P4-020, user decisions 2026-12-06):

- It is entered from the dashboard quick action "Edit bars" or the button at the top of Settings → Bars, and left with Done or Escape. IPC: `qs ipc call editmode enter|leave|toggle|status`.
- While it is on, every bar is shown (also hidden and auto-hide ones), widgets are outlined and open no panels, and the desktop area is dimmed. A panel in the middle of the monitor where it started holds the selected widget's actions (size, hide, remove, widget settings), each bar's visibility, "Add" (the types that fit the bar and its hidden widgets) and Done.
- Widgets are moved by dragging them to any section of any bar of the same monitor; a bar the widget does not fit is marked and refuses the drop.
- Keyboard: Tab and Shift+Tab select widgets, arrows move the selected one, Ctrl+arrow moves it to the bar on that side, Delete removes it, H hides it, + and − resize it, Enter opens its settings, A adds to its bar, V changes its bar's visibility, Ctrl+Z undoes a removal and Escape is Done.
- Removing is immediate and can be undone for 8 seconds, with no dialog.
- Only widgets with a width setting can be resized (window title and media), within that setting's limits.
- Every change is checked and saved at once, like Settings → Bars, and shows on every monitor.

## 6.4 Layout Profiles

Support multiple saved widget distributions.

Users can:

- Save layouts.
- Rename layouts.
- Duplicate layouts.
- Delete layouts.
- Restore the default layout.
- Switch between saved layouts.

Implementation (P4-021): a layout is the four bars' visibility and widgets. They are managed at the top of Settings → Bars: save the current bars under a name, save later changes into the layout in use, apply, rename, duplicate, delete (after a confirmation) and restore the default layout. When the bars show a layout that is saved nowhere, applying another one or the default asks first, since it would be lost. Names are 1 to 40 characters and unique; a layout that is not valid (for example edited by hand) is marked and never applied. IPC: `qs ipc call layouts list|save|update|rename|duplicate|apply|restoreDefault|remove`.

---

# 7. Panels and Dashboard Behaviour

## 7.1 General Panel System

Panels extend inward from the perimeter bars.

They must appear visually connected to the corresponding bar or indicator.

Panel behaviour:

- Floating surfaces.
- Selective blur.
- Rounded corners.
- Adaptive dimensions.
- Smooth opening and closing.
- Keyboard navigation.
- Focus management.

## 7.2 Contextual Dashboards

Hovering over supported indicators opens contextual dashboards.

Hover is informational only.

It must never trigger actions or change system state.

The pointer must be able to move from the indicator into the dashboard without closing it.

Close the dashboard when the pointer leaves both the trigger and dashboard, using a reasonable delay or tolerance.

## 7.3 Main Panel Navigation

Opening another main module may replace the current main view inside the same panel.

When possible:

- Preserve scroll position.
- Preserve control values.
- Restore previous keyboard focus.

## 7.4 Closing Behaviour

- Escape closes the active panel or subpanel.
- Clicking outside closes the active panel.
- Closing behaviour must be consistent across modules.

## 7.5 Subpanels

Subpanels open laterally from the main panel.

A maximum of two simultaneous subpanels is allowed.

When a third subpanel is opened, close the oldest one.

Provide a visible back-navigation control.

Escape closes the subpanel under the pointer, or the newest one when the pointer is on none. A click on an empty part of the main panel closes its subpanels.

---

# 8. Visual Design System

## 8.1 Design Tokens

Use semantic design tokens rather than hardcoded colors.

Token names and roles are defined in `DESIGN_PATTERNS.md` §1 (camelCase, for example `surface`, `surfaceElevated`, `text`, `textMuted`, `border`, `accent`, `warning`, `error`, `success`). This specification does not define a competing list.

## 8.2 Wallust Integration

Wallust is the primary source of automatic colors.

The shell must:

- Read the generated palette.
- Apply semantic colors consistently.
- Update colors when the wallpaper changes.
- Animate palette transitions.
- Allow per-module overrides.

Wallust availability must be checked during system inspection.

The palette is regenerated by the user's existing wallpaper-change script, which runs Wallust at the same moment the wallpaper changes. Whether mao-shell triggers regeneration itself is decided in Phase 1. Automatic colours come only from Wallust and the wallpaper. Modules and components never hardcode colours. The only literal colour values allowed are the documented fallback palette inside `services/theme/` (used when Wallust output is unavailable, `DESIGN_PATTERNS.md` §1).

## 8.3 Palettes

Wallust defines the colours (user decision, 2026-12-17). Users can:

- Choose among named Wallust variants of the current wallpaper's palette: Normal (the user's own Wallust mode), Complementary, Intense, Soft, Sober and Light, each made by Wallust from the same image with another palette mode.
- Choose which variant is applied automatically when the wallpaper changes, one choice for every wallpaper; by default Wallust's own palette (Normal).
- Preview a palette by pointing at it (or focusing it) without applying it.
- Return to automatic Wallust colours by choosing Normal.

The variants are shown as cards (the palette's background, its accents and its name in its text colour, the chosen one outlined) in Settings → Appearance → Colours, in the panel of the palettes bar widget and in the palettes dashboard tile (2×1, 4×1, 2×2) (user request, 2026-12-18).

The variants of every image in the wallpaper folder are made little by little in the background, the current wallpaper's first, and kept until the image is removed, so none is made twice (user decision, 2026-12-17). A chosen variant is applied through Wallust (`wallust cs`), so the user's other Wallust templates follow it; with the user's own palette script, the script runs first and the variant is applied after it, the variant staying on screen meanwhile. Custom palettes made by the user were tried and removed (user decision, 2026-12-18: not useful).

## 8.4 Transparency and Blur

- Default values are configurable.
- Global blur settings are available.
- Individual modules may override blur and transparency.
- Bars and extended panels have independent settings.
- Use selective blur rather than applying blur indiscriminately.

### Window look of Hyprland (P5-030, user decisions 2026-12-19 and 2026-12-22)

Settings → Windows (Desktop group) changes Hyprland's gaps between windows (`gaps_in`), gaps to the screen edge (`gaps_out`), border size and rounding. Each is a number in pixels with a "Hyprland" button: marked, Hyprland's own value is used and shown in the empty field. "Borders in the palette's colours" (off by default) paints the active window's border with the palette's colour 3 and the others with colour 0, the colours the user's Hyprland theme reads from Wallust, but at once on every palette change (Hyprland itself only reads them when its configuration loads).

mao-shell applies these values live and never edits the user's files. Hyprland's own values are kept before the first change and put back when every value is Hyprland's again and the palette borders are off; after a configuration reload what is set is applied again. Only a Lua configuration (`hyprctl eval`) is supported; with a `hyprland.conf` nothing is applied and the service reports it (its status and the log); Settings does not show it yet.

## 8.5 Window Effects

Window effects are configured through Hyprland rules.

mao-shell provides a UI for managing these rules (user decision 2026-12-22, replacing "only blur and transparency per application"):

- General rules for every window and rules for specific applications, like a hand-written Hyprland rules file.
- Effects and behaviour per rule: opacity (active and inactive), blur, shadow, border size and colour, rounding, dim, animations, opaque, xray; float, fullscreen, maximize, pin, centre, size, workspace, monitor (chosen among the connected ones), idle inhibition, keep aspect ratio and no initial focus. What a rule does not set is left as it is.
- Rules are in Settings → Windows → Window rules: each can be turned on and off, edited, moved within its group and removed. General rules apply first and application rules win over them; within a group, the later rule wins.
- Import: a Lua file chosen in a file dialog is read, never run for real or edited, and its rules are listed; the chosen ones become mao-shell's, replacing those of the same name. Rules that match on something other than class and title, or that set nothing mao-shell knows, are listed with the reason and cannot be imported.
- mao-shell's default rules are the user's own (user decision 2026-12-22).
- Needs a Lua Hyprland configuration; importing needs `lua`, and the file dialog `zenity`.
- Rules are applied live to Hyprland when they change, at start and after a configuration reload.
- Whether mao-shell's rules are also written to a Hyprland configuration file is decided with the installation (Phase 8); until then they hold while mao-shell runs.

The open applications are listed with their opacity and blur now, and a rule can be started from any of them with its Hyprland window class filled in; a class can also be typed.

**Hyprland's settings (P5-031).** mao-shell shows and changes Hyprland's own settings from Settings, applied at once and never written to the user's files; "Hyprland" beside each one leaves the value of the user's configuration:

- **Effects**, **Mouse and keys** and, in **Animations**, the block "Windows (Hyprland)": the settings touched most.
- **Displays:** resolution, refresh rate, scale, position and rotation of each connected display. A change has to be kept within 15 seconds or it goes back by itself.
- **Advanced Hyprland:** every other option Hyprland lists, by category, only those mao-shell changes, or found by words, with Hyprland's own explanation (in English). Those of another section lead to it; those that could leave the session unusable, or whose value Hyprland does not tell, are shown with the reason and cannot be changed.
- **Import from Hyprland:** the options, animations, curves and displays of a `.lua` file, which is only read, beside what Hyprland has now; the chosen ones replace mao-shell's. What cannot be imported (gestures, per-device settings, border colours, keyboard layout) is listed with the reason.

## 8.6 Typography

Use a clear typographic hierarchy.

- Expressive headings.
- Readable body text.
- Monospaced numerals where useful.
- Three levels: headings (larger, semibold), body text and notes (smaller, muted).
- The interface, headings and numbers fonts can be chosen in Settings → Appearance among the installed fonts (decided 2026-12-16).
- Consistent spacing.
- Adaptive density.

## 8.7 Iconography

The initial release uses a consistent custom icon style.

- Active and inactive variants.
- Warning and error variants.
- Wallust-compatible accent colours.
- No icon-pack selector in the initial release.
- The user can replace individual icons, and can always return to the base icons, one by one or all at once (decided 2026-12-02).

Future customization may be added.

## 8.8 Accessibility

Provide:

- Compact, normal and enlarged density modes.
- Independent font scaling.
- Independent UI element scaling.
- High contrast mode.
- Reduced motion.
- Disabled animations.
- Keyboard navigation.
- Visible focus indicators.
- Accessible labels for controls and icons.
- Screen reader compatibility where supported by QML and the Wayland environment.

---

## 8.9 Reference Terminal (P5-035, user decision 2026-12-24)

Mao-Term (a separate project of the same author) is mao-shell's terminal; it is optional and works without mao-shell.

- When installed, terminal applications and updates open in it. A terminal named in `applications.terminal` or `$TERMINAL` wins; without Mao-Term, the others are used.
- mao-shell gives it its colours, live with every palette change: the background, text, accent and the 16 terminal colours. Red, green and yellow stay recognisable, and all are readable on the background (more so with high contrast).
- Settings → Terminal: mao-shell's look on or off, font, letter size and opacity. Font, size and opacity can stay Mao-Term's own. Off, Mao-Term has its own look back.
- The user's Mao-Term configuration file is never changed.

# 9. Perimeter Bar Widget Distribution

## 9.1 Top Bar

Suggested layout:

**Left**
- System update indicator.
- Power menu.

**Center**
- Hyprland workspaces.
- Active window title.

**Right**
- CPU usage.
- RAM usage.
- GPU usage.
- Microphone and volume.
- Bluetooth.
- Network.
- Clock and calendar.
- Additional configurable widgets.

The General Dashboard and Control Center button is on the right bar (§21.1), not on the top bar.

mao Assistant may also be placed on a bar.

## 9.2 Bottom Bar

Suggested widgets:

- Media player, in the center.
- Audio visualizer, as moving bars on both sides of the media player (§12).
- Additional configurable widgets.

## 9.3 Left and Right Bars

Both sides support configurable widgets.

The right bar also hosts:

- General Dashboard and Control Center button (§21.1).
- Notification indicator.
- Notification extensions.
- System tray.
- Additional configurable widgets.

### Additional widgets (user decision, 2026-12-06)

Available for any bar, placed by the user (Desktop Edit Mode):

- Power menu button (top left in the default layout).
- Weather: current conditions icon and temperature; hovering opens the weather card.
- Quick utilities: screenshot, clipboard history, Do Not Disturb, keep the screen on (idle inhibition) and keyboard layout.
- Keyboard layouts (P5-029, user requests 2026-12-18): Settings → Keyboard chooses up to four layouts in order among the layouts and variants xkb offers (a search), with a drawing of the keyboard of the one pointed at (Spanish, English US and UK, French, German, Italian, Portuguese and Latin American; the others by name). mao-shell applies them to Hyprland at start and on every change without editing the user's files (`hyprctl eval`, or `keyword` with hyprland.conf); Hyprland's own layouts are kept and come back when the list is emptied, and the active layout stays when it is still chosen. The keyboard widget's click switches to the next one; hovering it opens a panel with one button per layout (a right click pins it); the dashboard tile's layout chips switch too.
- Open applications: an icon for each running program; a click focuses it, the active one is marked, hovering shows the application's logo, large, with its name and its windows. Icon size is a share of the bar's thickness, set in Settings → Open applications (70 % by default).
- Quick application menu: a button with the user's favourite applications.
- Digital wellbeing (P5-020): today's time in use beside the icon; hovering or a click opens the session's ring and legend (§33.1).

## 9.4 Workspaces

Workspaces should use rounded pills or segments.

Display:

- Active workspace.
- Occupied workspaces.
- Empty workspaces.

Requirements:

- Smooth transitions.
- Click to switch.
- Mouse wheel over the widget switches to the next or previous numbered workspace of that monitor, stopping at the ends (user request, 2026-12-06; can be turned off in the widget's settings).
- Dynamic workspace support.
- Special workspace support.
- Monitor-aware workspace information.

## 9.5 Active Window Title

- Display only when space permits.
- Truncate intelligently.
- Hide when the bar becomes crowded.

---

# 10. Resource Monitoring

## 10.1 Bar Indicators

Show compact values for:

- CPU usage.
- RAM usage.
- GPU usage.

## 10.2 Performance Dashboard

Include:

### CPU
- Overall utilization.
- Per-core utilization.
- Temperature.

### Memory
- Used memory.
- Available memory.
- Total memory.

### GPU
- Utilization.
- Temperature.
- VRAM usage.

### Additional sensors
- CPU fan RPM, if available.
- GPU fan RPM, if available.
- Other useful hardware sensors when reliable.

Unavailable metrics must be hidden rather than displaying fabricated values.

Inspect hardware and available sensor interfaces before implementation.

---

# 11. Audio and Microphone

## 11.1 Integration

Detect the current audio stack.

Prefer PipeWire and WirePlumber when available.

Adapt to PulseAudio or another installed stack when necessary.

Do not create competing audio services.

## 11.2 Bar Behaviour

- Speaker indicator.
- Microphone indicator.
- Real-time state.
- Click speaker to toggle output mute.
- Click microphone to toggle input mute.
- Mouse wheel over the widget changes the speaker volume, or the microphone volume over its icon, in configurable steps (default 5 %); the wheel never raises a volume above 100 % (user request, 2026-12-06).

Hover opens a combined audio dashboard.

## 11.3 Audio Dashboard

Include:

- Output volume.
- Input volume.
- Output mute.
- Microphone mute.
- Output device selection.
- Input device selection.
- Selected device names.

Use a circular volume dial rather than a conventional slider for the primary output volume control.

Inside the dial, a sound ring moves with the audio (the visualizer's data, §12; the palette's accent; still with reduced motion and while nothing plays). Settings → Sound can hide the dial (`audio.dial`; the ring then takes its place) and the ring (`audio.ring`), both shown by default.

Hover must never change audio state.

---

# 12. Audio Visualizer

## 12.1 General Behaviour

The bottom bar includes an optional system-wide audio visualizer.

It should be inspired by CAVA but have its own visual identity.

## 12.2 Audio Source

Capture system output audio rather than relying on a specific application.

Prefer PipeWire integration when available.

Do not create competing audio capture services.

## 12.3 Visual Style

Default:

- Asymmetric layout.
- Fluid wave-like movement.
- Subtle appearance.
- CAVA-style bars on both sides of the media player (user decision, 2026-12-03), drawn as part of the bottom bar's own shape, so the bar itself seems to move with the sound (user decision, 2026-12-06).
- By default a smooth wave of the sound's frequencies; while sound plays the bottom bar gets thinner beside the player and the wave rises from there, in the bar's colour with the palette's colours blended in little by little from just above its foot, more the higher it rises (the primary low, the secondary around the bar's edge, the accent at the top), with the bar's own opacity, and fading out toward the wave's ends, by the player and at the far end (user requests, 2026-12-22). The wave stays under the windows and stops at the other widgets of the bottom bar and at the edges of a panel open on it (the player's own panel widens its gap) (user decision, 2026-12-14). Other styles: a travelling wave and bars (user decisions, 2026-12-08).
- Wallust-compatible colours.

Configurable:

- Visualization style.
- Sensitivity.
- Height, and how much thinner the bottom bar gets while sound plays.
- Intensity (lifting quiet sound) and the colour gradient.
- Animation behaviour.

The visualizer remains idle when no sound is playing.

It can be disabled without hiding the bottom bar.

Use the native Quickshell PipeWire integration when it provides the required audio data. CAVA is used only if native capture is insufficient, verified in Phase 3. The visualizer stops capturing when it is hidden or when no audio is playing.

---

# 13. Media Player

## 13.1 Integration

Use MPRIS as the primary interface.

Support compatible players such as:

- Spotify.
- Firefox.
- VLC.
- Other MPRIS-compatible applications.

Do not implement Spotify-specific integration as the primary architecture.

## 13.2 Bar Widget

Display:

- Track title.
- Artist.
- Small cover image.
- Playback state.
- Source application icon.

## 13.3 Interaction

Click playback controls to pause or resume.

Hover opens the media dashboard.

## 13.4 Media Dashboard

Display:

- Larger cover art.
- Track title.
- Artist.
- Previous.
- Play/pause.
- Next.

When multiple players are active, allow selecting the active player.

Prioritize the most relevant active player.

The media widget and audio visualizer must operate simultaneously.

If technically supported, clicking the cover may open the source application.

---

# 14. Network

## 14.1 Detection

Inspect the installed network management infrastructure.

Do not assume NetworkManager or systemd-networkd.

Reuse the existing manager.

## 14.2 Contextual Dashboard

Display:

- Connection status.
- Connection type.
- Wi-Fi SSID.
- Local IP address.
- Wi-Fi signal strength.
- Network traffic or connection speed.

## 14.3 Control Center

Provide:

- Wi-Fi enable/disable.
- Ethernet status.
- VPN status and controls.

## 14.4 Wi-Fi View

Show:

- Available networks.
- Current connection.
- Connected network details.
- Active versus available state.

All displayed states must reflect the actual system.

---

# 15. Bluetooth

## 15.1 Integration

Reuse the existing Bluetooth infrastructure.

Prefer BlueZ when available.

Do not create another Bluetooth daemon.

## 15.2 Bar Behaviour

- Hover opens contextual information.
- Click opens the Bluetooth dashboard.
- Clicking the indicator must not directly toggle Bluetooth.

## 15.3 Contextual Dashboard

Display:

- Bluetooth enabled/disabled state.
- Connected devices.
- Device names.
- Device types.
- Connection status.
- Battery level when available.

## 15.4 Bluetooth Management

The Control Center must support:

- Enable/disable Bluetooth.
- Connect devices.
- Disconnect devices.
- Pair devices.
- Remove paired devices.
- Inspect device details.

## 15.5 Pairing

Support authentication methods provided by the device and Bluetooth stack:

- PIN.
- Passkey.
- Numeric comparison.
- Authorization.
- Confirmation.

Use shell-native pairing dialogs where infrastructure permits.

Explain the requested action clearly.

## 15.6 Device Categories

Organize devices into:

- Audio: headphones, headsets, speakers.
- Input: keyboards, mice, game controllers.
- Other: phones and miscellaneous devices.

Use category-specific icons and states.

The category model must be extensible.

---

# 16. Clock, Calendar and Weather

## 16.1 Clock

Display time in the top bar.

Use locale-aware formatting.

## 16.2 Contextual Dashboard

Include:

- Prominent clock.
- Date.
- Calendar.
- Weather card when the weather is joined to the clock (Settings → Weather: its icon and temperature before the hour too); the weather also has a bar widget of its own (P5-007).
- Timer and stopwatch (user request, 2026-12-07): a countdown timer (presets, minutes and seconds, start, pause, reset) that ends with a notification and a short sound (can be turned off), and a stopwatch (start, pause, reset). They have a bar widget of their own (icon and running time; a click starts or pauses the timer from a default duration set in Settings, a right click opens the card) and can be joined to the clock (Settings → Timer): its icon before the hour, with the time while one runs or is paused, and the card in the clock's panel. The running time sits on a pill of the palette's accent, so it follows the wallpaper's colours. They do not survive a restart of the shell.

## 16.3 Weather Provider

Use Open-Meteo initially.

The provider must be isolated behind a replaceable service interface.

Do not require an API key for the intended non-commercial use.

## 16.4 Location Resolution

Use this priority:

1. Automatic approximate IP geolocation.
2. Last successfully resolved location if automatic detection fails.
3. Manual configuration.
4. Manual city or coordinates.

Store the resolved location locally to avoid repeated lookups.

IP geolocation is approximate and may be inaccurate when using a VPN.

Automatic IP geolocation is enabled by default. The user can disable it, in which case the manual options apply.

Do not assume a GPS or desktop geolocation service exists.

## 16.5 Weather Information

Display:

- Current temperature.
- Feels-like temperature.
- Weather condition and icon.
- Daily high and low.
- Precipitation probability.
- Humidity, wind speed, direction and gusts, pressure, UV index with its level, visibility and cloud cover (user request, 2026-12-04).
- Today's precipitation amount, sunrise and sunset (user request, 2026-12-04).
- Hourly forecast.
- Five-day forecast.

## 16.6 Refresh and Cache

- Periodic refresh.
- No network request every time the dashboard opens.
- Cache valid results.
- Show loading and error states.
- Retain the last valid data while offline.
- Indicate when retained data is stale.

Exact refresh interval and cache lifetime should be selected during implementation.

---

# 17. System Updates

## 17.1 Sources

Check:

- Official Arch repositories.
- AUR packages through the installed helper.

The AUR helper is yay. Detect its presence before use. The periodic check does not require root. Applying updates requires root and runs only when the user starts it in a terminal. The non-root check method is verified in Phase 3.

Do not introduce another package manager.

## 17.2 Bar Indicator

Always display the package update icon.

States:

- Neutral/green: no pending updates.
- Amber: updates available.
- Red: check failed.

Display the number of pending updates.

Avoid double-counting packages.

Hover shows the age of the newest available update when reliable.

Click opens a terminal for manual review and update.

## 17.3 Update Age

For official repositories, use package build dates when reliable.

For AUR packages, use available package metadata timestamps.

Do not present unreliable timestamps as exact publication dates.

If no reliable timestamp exists, show update availability without inventing an age.

## 17.4 Behaviour

- Check every three hours.
- Store the last valid result.
- Store the last check timestamp.
- Avoid unnecessary repeated checks.
- Retain the last valid result if a check fails.
- Clearly distinguish failed checks from no pending updates.
- Never download or install OS updates automatically.

---

# 18. Power Menu

Include:

- Suspend.
- Reboot.
- Shutdown.
- Log out.

Behaviour:

- Suspend executes directly.
- Reboot requires a shell-native confirmation dialog.
- Shutdown requires a shell-native confirmation dialog.
- Log out requires a shell-native confirmation dialog, because it closes every application (user decision, 2026-12-02).
- Lock screen is a separate quick action.

Hover must never execute destructive actions.

Appearance (user request 2026-12-14): large buttons, about a tenth of the screen's width each, over the whole screen blurred and darkened. Settings → Power menu: size, blur on or off and how dark the screen behind gets.

---

# 19. Application Launcher and Global Search

## 19.1 General Design

The Launcher replaces Rofi gradually.

Appearance:

- Centered floating window.
- Initial width around 45% of the screen.
- Responsive and configurable dimensions.
- Compact initial state.
- Expand when entering specialized modes.
- Translucent background.
- Selective blur.
- Smooth animations.
- The screen behind it darkened; blurring it is optional, off by default (user decision 2026-12-14).
- Settings → Launcher: size of the text and of the icons, blur on or off and how dark the screen behind gets.
- Position (user decision 2026-12-14, P5-025): centred without a bar, or growing out of any bar (top, bottom, left, right) like the widget panels, at its start (left or top), middle or end; chosen in Settings → Launcher (position and place on the bar).
- Mode buttons under the search field (Applications, Windows, Calculator, Files, Clipboard, Commands): a click or Ctrl+Tab / Ctrl+Shift+Tab switches mode and keeps the query; the prefixes still work.
- Windows mode ("w "): the open windows by title and application; Enter focuses one.
- Before typing, a row with the favourite applications and then the last launched ones (local usage counts); a click or Ctrl+1..9 launches one.

Focus the search field immediately.

Keyboard navigation must be supported.

Escape closes the Launcher from every mode.

## 19.2 Application Search

Display applications immediately when opening the Launcher.

Requirements:

- Most-used applications first.
- Usage-frequency tracking.
- Live filtering.
- Application icon.
- Name.
- Description when available.
- Launch on selection.
- Close Launcher after launching.
- Empty state when no results exist.

Do not create a separate favorites section in the initial design.

## 19.3 File Search

Prefix:

`f`

Search the user's home directory and subdirectories.

Include hidden files and directories by default, such as:

- `.config`
- `.bashrc`
- `.ssh`

Use:

- Substring matching.
- Fuzzy matching.
- Relevance ordering.
- Live results.

Open files with their default application.

Provide a clear empty state.

## 19.4 Calculator Mode

Prefix:

`c`

Entering calculator mode changes the Launcher into a dedicated calculator interface.

Supported:

- Basic arithmetic.
- Parentheses.
- Percentages.
- Powers.

Show expression and result.

Enter displays the result inside the Launcher.

Do not automatically copy results to the clipboard.

Errors must be concise and must not close the Launcher.

## 19.5 Command Mode

Prefix:

`!`

Display a simplified terminal-like interface inside the Launcher.

This is not a persistent shell session.

Each command executes as an independent process.

Display:

- Standard output.
- Standard error.
- Exit code.

Support:

- Consecutive commands.
- Per-session command history.
- Up/down history navigation.
- ANSI colours where feasible.

Do not persist:

- Shell variables.
- Working directory.
- Session state between commands.

Do not require an external terminal to display command results.

### Safety

Only commands in an explicit allow-list may run. Free-form command execution is not supported. Commands outside the allow-list are rejected with an explanation. Each allowed command runs through controlled process handling.

Never concatenate arbitrary user input directly into an unsafe shell command string.

Interactive and long-running command behaviour must be defined during implementation.

## 19.6 Global Local Search

The Launcher is a local global search interface.

Search categories include:

- Installed applications.
- Files and directories.
- mao-shell settings.
- mao-shell modules.
- System actions.
- Connected devices.
- Clipboard history.
- Wallpaper and shell features.

Do not include web search results.

Internet search belongs to mao Assistant.

## 19.7 Settings Search

Search results can directly open the corresponding mao-shell settings section.

Examples:

- Bluetooth.
- Transparency.
- Animations.
- Notifications.
- Shortcuts.
- Accessibility.

## 19.8 Quick Actions

Allow direct actions through search keywords.

Examples:

- Shutdown.
- Reboot.
- Suspend.
- Lock screen.
- Empty trash.
- Toggle Do Not Disturb.
- Enable/disable Bluetooth.
- Enable/disable Wi-Fi.
- Change audio devices.
- Open a module or settings page.

Reversible actions may execute directly.

Destructive or sensitive actions require confirmation.

Operations requiring permissions must request explicit authorization.

## 19.9 Custom Commands and Actions

Allow users to create custom actions.

Each action may define:

- Name.
- Description.
- Keyword.
- Icon.
- One or more steps.
- Optional keyboard shortcut.

Support chained actions.

Example:

`gaming`

May:

- Open Steam.
- Activate a visual profile.
- Launch selected applications.
- Prepare a gaming environment.

Use restricted permissions by default.

Sensitive actions require authorization.

Implemented (P5-019, scope agreed with the user 2026-12-19): actions are made in Settings → Launcher → Actions (`launcher.actions`), up to 50, each with a name, a keyword (lower case, digits and hyphens), an optional description, one of mao-shell's icons, "Ask before running it" (on by default), an optional global shortcut `mao-shell:action-<keyword>` (registered, never bound by mao-shell) and up to 12 steps run in order:

- an installed application, not opened again while it already has a window (user request 2026-12-19: switching to a profile whose action opens Steam and Brave must not open them twice);
- a mao-shell action: Do Not Disturb, Wi-Fi, Bluetooth, an audio output or input, connecting or disconnecting a paired Bluetooth device, a visual profile, a palette, opening the dashboard, Control, power menu, wallpapers, settings or launcher, pausing or resuming the clipboard history, locking, and the session actions (which keep their own confirmation);
- a command of the user's own: a program and its arguments, run without a shell (no pipes, redirections or variables), detached, from the home folder;
- opening a file, folder (absolute or `~/` path) or `http(s)://` address with the default application (xdg-open).

The launcher finds them by name, keyword or description, above the other results (the exact keyword first). A failing step is logged and the next ones run; an action or step that is not valid is never run, and one without steps (still being made) is not offered.

## 19.10 Search Behaviour

The Launcher must prioritize local results and remain fast.

No web results should be mixed with local results.

mao Assistant is responsible for external information and web searches.

---

# 20. Wallpaper Selector

## 20.1 Appearance

A full-screen view (redesigned at the user's request, 2026-12-06):

- Behind everything, the previewed image (the one under the pointer, else the selected one) at full size, dimmed and cross-faded.
- A carousel of slanted cards, the selected one large in the middle. It is endless (user request, 2026-12-06): the last card is followed by the first, and there are cards on both sides of the selected one.
- A toolbar with the previewed image's name, the search and a colour filter.
- The previewed image's Wallust palette (§20.5).

Left and Right move through the carousel, Up and Down change the colour filter, Enter applies, Escape or a click outside closes.

## 20.2 Wallpaper Source

Provide one configurable root directory.

Example:

`~/Pictures/Wallpapers/`

Scan recursively through all subdirectories.

Display supported images in one unified gallery.

Avoid duplicate entries.

Invalid or inaccessible images must not prevent the selector from working.

## 20.3 Applying Wallpapers

A single click applies the selected wallpaper to all monitors.

No additional confirmation or Apply button.

The first entry of the carousel is always "Random" (user decision, 2026-12-06): it applies any image of those shown (every image, or the matches of the search and the colour filter), other than the current one. It shows the image it will apply, and that is the one applied: the image is picked when the selector opens, and again only when the search or filter leaves it out; it does not change when the selection passes over it (user decision, 2026-12-06). The selection starts on it; a search or filter moves it to the first match.

The selector closes once the wallpaper is shown (user decision, 2026-12-06); when applying fails it stays open and shows the error.

The Wallust palette is regenerated by the existing wallpaper-change script at the same moment the wallpaper changes (see §8.2).

No per-monitor wallpaper selection in the initial design.

## 20.4 Thumbnail Cache

Generate and persist thumbnails.

Reuse cached thumbnails when opening the selector.

Regenerate thumbnails when the original image changes.

Hover previews the image full size behind the carousel.

Hover never applies a wallpaper.

## 20.5 Wallust Palettes

Requested by the user on 2026-12-06. The folder is meant to hold a chosen set of wallpapers rather than a large collection.

- The Wallust palette of every image in the folder is made ahead of time, in the background, with the user's own Wallust settings (without their templates), for every image however many there are, so changing the wallpaper is instant (user decision, 2026-12-17; until then up to 400 images). Only the resulting palette is kept, next to the thumbnails (a few hundred bytes per image): Wallust's own cache, 20 to 120 MB per image, is not kept (user decision, 2026-12-06). Palettes are made again when an image changes and removed with it; one that failed is tried again once each time mao-shell starts.
- Without a palette script, applying uses the kept palette (`wallust cs`), so the user's Wallust templates are updated at once without working out the palette again. A user's own script still runs Wallust on the image.
- The selector shows the previewed image's palette.
- The colour filter has one swatch per colour family found in those palettes (red, orange, yellow, green, cyan, blue, purple, pink, grey). Every swatch takes its colour from the palettes, and choosing one shows the images that have that family.
- When the applied image already has its palette, mao-shell's colours change as soon as the wallpaper is shown. The palette script still runs as in §20.3.

## 20.6 Animated Wallpapers

Requested by the user on 2026-12-24: the wallpapers of their Wallpaper Engine library (Steam Workshop), animated, drawn by `linux-wallpaperengine` when it is installed.

- The last filter of the selector shows them, with their preview and name; "Random" there picks among them. The filter is not shown without the program or a library.
- They are always without sound, whatever they contain (user decision). Scenes made to follow the music still move with what is playing.
- One click applies one to every monitor. It comes back by itself when mao-shell starts, and choosing a normal image turns it off.
- The palette comes from a capture of the wallpaper itself, taken the first time it is used and kept with the thumbnails; that image is also what the lock screen uses and what stays if the wallpaper cannot be shown.
- They pause while a window is full screen and while the session is locked.
- The library is found by itself in the installed Steam, in any of its library folders (user request, 2026-12-24); Settings can point to it instead, with the folder of Steam, of Wallpaper Engine or of its wallpapers.
- Web pages and applications cannot be shown by the program, nor can the few wallpapers known to come out wrong: they are marked "Not supported", cannot be applied and never come up at random (user decision, 2026-12-24). Those without a type are not listed.
- Settings → Wallpapers: frames per second (30 by default), following the mouse, the depth effect and the library's folder. The library is only read.

---

# 21. General Dashboard and Control Center

Both views share the same integrated panel infrastructure.

## 21.1 Access

- Dedicated button on the right bar.
- Global Hyprland shortcut.
- Exact shortcut selected after inspecting existing bindings.

## 21.2 Panel Design

- A bar panel: it grows out of the bar from the access button, like the widget panels (§7), or from the middle of the right bar when that monitor has no button (user decision, 2026-12-10, replacing the floating panel detached from the screen edges).
- Stable base dimensions, set by the user: a grip on the corner away from the bar resizes it by dragging or with the arrow keys, within the monitor; double click or Home restores the default (P5-024).
- Responsive to resolution and scaling.
- Asymmetric layout.
- Selective blur.
- Rounded corners.
- Transparency.
- Fixed left navigation sidebar.
- Main content on the right.
- Subpanels inside the same panel, on the side away from the bar.

The panel must not resize unpredictably based on its content; open subpanels widen it.

## 21.3 Navigation

- Lateral navigation between main views.
- Click opens a subpanel.
- Hover previews information only.
- Visible back arrow.
- Escape closes active panel or subpanel.
- Preserve scroll and control values where feasible.

Maximum two simultaneous subpanels.

Opening a third closes the oldest.

### Pages
- The sidebar lists the dashboard's pages (P5-026, user decisions 2026-12-15): General, Control and any the user adds, each a grid of tiles edited the same way.
- General and Control can be renamed, get another icon and have their tiles edited, but not be deleted. Pages the user adds can also be deleted (a second click confirms). At most 12 pages.
- In edit mode, "Page" shows the page's name (empty keeps the built-in name), a grid of mao-shell's icons to choose its icon (a new page starts with General's icon; an icon of one's own is set in Settings → Icons), moving it up or down, a new page and deleting it.
- Every page is kept in `dashboard.pages`.

## 21.4 General Dashboard

The first page (P5-024, user decisions 2026-12-10 and 2026-12-11) is a header over a grid of tiles that the user edits inside the panel. Every page is drawn and edited the same way.

### Header
- A blurred crop of the current wallpaper, cut to the panel's corners (the palette's colours when no wallpaper is known), with a greeting for the part of the day, a large clock, the date and the current weather.
- A new wallpaper is wiped in while the bars sweep in its colours; with less motion it changes at once.
- An option of each page, set from edit mode: on for General, off for Control and new pages.

### Tiles
- Packed in as many columns as the panel's width allows, scrolled when they do not fit; each tile is `w`×`h` cells within the sizes its type has something to show for, and draws from the room it has (lists show as many rows as fit, the main value grows).
- Every bar widget that makes sense is a tile: clock, weather, calendar, performance, network, devices, quick actions, files, workspaces with their open applications, active window, launcher search, sound, music, Bluetooth, notifications, timer, updates, clipboard, favourite applications, keyboard layout, Do Not Disturb, keep awake, screenshot, power and system tray. A click opens its detail as a subpanel where it has one.
- Appearance tiles (P5-028, user request 2026-12-18): the visual profile, the size (interface scale and text size) and accessibility (high contrast, reduced motion, animations), changing the same settings as Settings → Appearance; and the palettes tile (§8.3).
- Live visuals: rings and short history graphs for CPU, memory and GPU; the music tile's cover and the sound wave (from the shared visualizer, no second capture).
- Organic shapes: cards with soft, irregular curved edges that move slowly while the panel is shown at the full motion level, and stay still otherwise.
- Filled or transparent cards, for the whole panel or per tile.
- Tiles whose integration is missing are left out or dimmed.

### Editing
- The pencil enters edit mode: drag a tile to move it (the others make room), drag its corner grip to resize it, its gear shows its options, its ✕ removes it, "Add" lists the missing ones. Keyboard: arrows move, Shift + arrows resize, Delete removes. Done or Escape leaves. Every change is kept in the page's tiles.

Its content covers:

### Main information
- Large clock.
- Date.
- Calendar.
- Weather.

### System information
- Performance summary.
- Network state.
- Connected devices.
- Hyprland workspaces.
- Active window.

### Quick actions
- Lock screen.
- Screenshot.
- Do Not Disturb.
- System settings shortcut.

No quick light/dark toggle.

Wallust controls the automatic palette.

## 21.5 Control Center

The Control page of the dashboard (P5-026, user decision 2026-12-15): tiles to change things quickly and to reach settings, in a proposed layout the user can edit like any page. Its tiles can also be added to other pages:

- Quick toggles: Wi-Fi, Bluetooth, Do Not Disturb, keep awake, microphone mute and game mode (animations off), all together or one per tile; unavailable ones are dimmed.
- Sound with output and input device choice; sound, network and Bluetooth tiles name the backend they use (PipeWire, NetworkManager, BlueZ).
- Brightness and battery, only when the hardware has them.
- Shortcuts to mao-shell's settings sections and the installed system settings applications.
- Network, Bluetooth and power tiles shared with General.

It covers:

### Network
- Connection status.
- Wi-Fi.
- Ethernet.
- VPN.

### Audio
- Output volume.
- Microphone.
- Input/output device selection.

### Bluetooth
- Bluetooth state.
- Connected devices.
- Device management.

### Display
- Brightness when supported.

### System
- System settings shortcuts.
- Battery and power information when applicable.

Each main block may open a lateral subpanel.

## 21.6 Brightness

Provide a brightness slider when compatible hardware and system interfaces are available.

Hide unsupported controls.

## 21.7 Battery

Only show the battery block when a compatible battery exists.

Include:

- Battery percentage.
- Charging state.
- Estimated remaining time when available.
- AC connected/disconnected state.
- Low battery alerts.

Hide the block on desktops without a battery.

## 21.8 System Settings

mao-shell-specific settings must live inside mao-shell.

System-wide Linux settings should open installed native settings applications.

Do not create a replacement for every system configuration utility.

---

# 22. Notifications

## 22.1 Integration

mao-shell is the notification server. It uses Quickshell's native `NotificationServer` (`Quickshell.Services.Notifications`) and replaces dunst (§41).

Only one notification server can own the session bus name, so dunst must be stopped and its autostart disabled before mao-shell takes over. That change affects the user's desktop configuration and requires explicit authorization when it is made (AGENTS §26). Until then, development runs must not register the notification server on the user's session bus.

Do not run competing notification daemons.

## 22.2 Presentation

Notifications appear at the bottom of the right perimeter bar.

They expand inward as temporary extensions of the bar.

The design must remain visually integrated with mao-shell.

## 22.3 Grouping

Display one notification card per application.

All notifications from the same application are grouped.

Cards can expand to show individual notifications.

Preserve application-provided notification actions.

## 22.4 Notification Timing

Default behaviour:

- Normal notifications: five seconds.
- Important notifications: ten seconds.
- Persistent notifications: remain until withdrawn by the application or manually closed.

Hover pauses the timer.

Priority classification must be based on reliable notification metadata.

What a notification is (information, warning or error) comes from its category or icon and decides its looks. Its importance is the urgency the application declares, and decides its time and whether it passes Do Not Disturb. The user's rules by application win over both. The text is never used (user decision, 2026-12-04).

## 22.5 Notification Indicator

Keep a permanent notification indicator in the right bar.

Include:

- Bell icon.
- Visual indicator when unread notifications exist.
- Counter for unread notifications.

Hovering opens the notification panel to look only; a click pins it and marks the notifications as reviewed (user decision, 2026-12-10).

The indicator updates when notifications are reviewed.

## 22.6 History

Provide notification history inside the integrated panel.

Group history by application.

Allow cards to expand.

Retain history for seven days, then automatically delete expired entries.

## 22.7 Configuration

Allow:

- Enabling/disabling notification presentation.
- Configuring sound.
- Configuring notification behaviour.
- Reviewing notification history.

---

# 23. System Tray

Integrate a System Tray into the perimeter UI.

Use StatusNotifierItem/AppIndicator compatibility where available.

Support:

- Application icons.
- Contextual menus.
- Application-provided states.
- Configurable icon visibility.
- Configurable placement on any bar.

The tray must visually integrate with the perimeter bars.

Do not create a competing tray service.

---

# 24. Screenshot Integration

## 24.1 Existing Screenshot Tool

Reuse the screenshot tool already installed on the system.

The selected tool is flameshot. It is installed, as confirmed in the package database.

Do not implement a new screenshot engine unless there is a clear technical reason.

Preserve existing functionality such as:

- Region selection.
- Drawing and annotations.
- Colour tools.
- Clipboard copying.

## 24.2 Integration

Provide:

- Global shortcut.
- Dashboard access.
- Configurable screenshot destination folder.
- Shortcut to open the screenshot folder.

Allow changing the destination folder from mao-shell settings.

As implemented (P4-022, 2026-12-06):

- The dashboard has two quick actions, Screenshot (a region, after the dashboard closes) and Screenshots (opens the folder); both are hidden when flameshot is missing.
- Global shortcuts `mao-shell:screenshot` (a region) and `mao-shell:screenshot-folder`. The user's own Print binds keep working unchanged.
- Settings → Screenshots: the folder (empty: Screenshots in the user's pictures folder; created when needed) and whether each screenshot is also copied to the clipboard (on by default).
- flameshot's own configuration is never changed: the folder and the clipboard copy are passed with each capture.

---

# 25. Files and Trash

Add a lightweight Files section to the dashboard.

Include:

- Recently opened or modified files when reliable system information is available.
- Trash access.
- Restore deleted files.
- Permanently delete files.
- Open file location.
- Open the default file manager.

Reuse the installed file manager and desktop infrastructure.

Do not build a complete file manager.

As implemented (P4-025, 2026-12-06):

- A Files block in the General Dashboard (the three newest recent files and the number of items in the trash) opens the Files subpanel.
- Recent files come from the freedesktop `recently-used.xbel` that the user's applications keep; files that no longer exist are not shown. Each can be opened or have its folder opened; a button opens the default file manager.
- The trash is the home trash (the one Dolphin uses). Items can be restored to where they were, never over an existing file, or deleted for good; the trash can be emptied. Deleting and emptying always ask first. Trashes of other drives are not shown.

---

# 26. Clipboard History

## 26.1 Functionality

Provide a clipboard history manager.

Support:

- Text.
- Images.
- Preview.
- Search.
- Copy an existing item again.
- Delete individual entries.
- Clear history.
- Configurable history limit.
- Enable/disable history collection.

## 26.2 Integration

Inspect the existing clipboard infrastructure.

Avoid duplicate clipboard managers.

## 26.3 Privacy

Store history locally.

Provide controls to pause or disable recording.

Avoid collecting passwords and private content whenever supported by the clipboard infrastructure.

Sensitive data handling must be treated as an important requirement.

---

# 27. mao Assistant

## 27.1 Objective

mao Assistant is an integrated assistant interface designed to support future agents such as Hermes, OpenCode and other compatible backends.

The first implementation must focus on the frontend and architecture.

Do not couple mao-shell directly to a specific agent.

## 27.2 Initial Scope

Build:

- Chat interface.
- Conversation history.
- Text input.
- Voice input.
- Message rendering.
- Activity indicators.
- Stop/cancel controls.
- Expandable task interface.
- Backend abstraction layer.

Decided by the user on 2026-12-30, in place of postponing the agent: it works from the start with DeepSeek's API (Flash model), and can be changed for a private model on the machine (Ollama, LM Studio).

## 27.3 Interface

The assistant opens as a floating lateral panel.

Access through:

- Widget on any configured bar.
- Configurable global shortcut.

The panel:

- Overlays existing windows.
- Does not resize application windows.
- Can remain open while working.
- Closes with Escape, outside click or close button.

## 27.3.1 Mascot

The assistant has an animated mascot that the user chooses (user request, 2026-12-30). It shows whether the assistant is calm, listening, thinking, speaking or asleep.

Patterns set by the user (2026-12-30):

- A dark screen where the figures form out of terminal characters, dissolve and become the next one, in the manner of Matrix and the net sequences of Cyberpunk 2077.
- The character is an oni, a demon king (*maō*): only the face, without a body, with horns and fangs. It is drawn as a simple emblem: flat pieces separated by gaps, without shading or small details. The eyes are dark and light up when it speaks.
- It wears a long, flat hat, clearly wider than the face, with some trinkets hanging from the brim.
- The oni is final (2026-12-30): `assets/assistant/oni.svg`, and `oni-mask.svg` without the hat for small sizes. The user can choose among several characters in the same style, and wear or remove the hat in each one; the oni with its hat is the default.
- The drawing is the project's own. The pictures the user sends are references only and are not copied.

## 27.4 Conversation Features

Support:

- Persistent conversation history.
- Markdown.
- Code blocks.
- Structured information.
- Streaming when supported by the backend.
- Activity indicator.
- Stop execution.

## 27.5 Voice Input

The initial voice implementation is input-only.

Behaviour:

1. Activate microphone using a global shortcut or voice button.
2. Capture speech.
3. Transcribe speech into text.
4. Automatically submit the transcription to the agent when capture ends.
5. Display the transcription in conversation history.

Allow the user to stop or cancel capture.

The transcription engine must be independent of the agent backend. It is Whisper on the user's machine (user decision, 2026-12-30): the audio does not leave it. Text and voice can be chosen at any time.

## 27.6 Voice Output

The assistant answers in text and, when the user chooses it, aloud (user decision, 2026-12-30; before, text only). The speech engine is replaceable, so that a voice made by the user can be used.

## 27.7 Backend Architecture

Define an internal API abstraction and adapter interface.

Future integrations may support:

- Hermes.
- OpenCode.
- Other compatible agents.

One adapter for the chat completions format, with address, model and key (kept in the secret service). Details: `TASKS.md` §12.1.

## 27.8 Future Capabilities

The architecture should allow future agents to:

- Open applications.
- Search files.
- Execute commands.
- Inspect system information.
- Modify system settings.
- Control mao-shell modules.
- Use external tools.

## 27.9 Future Security Requirements

- Restricted permissions by default.
- Sensitive actions require explicit authorization.
- Show actions in progress.
- Allow stopping tasks.
- Authenticated connections.
- Distinguish proposed, authorized and executed actions.

The assistant uses the shell through a fixed list of tools (user decision, 2026-12-30: almost everything the shell does). Running free commands is not in the first version.

---

# 28. Profiles and Automations

## 28.1 Profile Categories

Support:

### Visual profiles
Settings → Appearance (P5-013, user decisions 2026-12-15). A profile sets the bars' and panels' opacity (one value: they are one shape), blur, the dashboard's cards, density and motion together:

- Minimal: opaque, no blur, transparent cards, reduced motion.
- Glass: 60 % opacity, blur, transparent cards.
- Balanced (default): 88 %, blur, filled cards.
- Compact: Balanced with less spacing, thinner bars and quicker animations.
- Custom: the user's values, kept while another profile is chosen; changing any detail switches to Custom.

Accessibility settings (high contrast, reduced motion, animations off) take precedence over the profile. Blur is turned off without touching the user's Hyprland configuration (the bars move to a layer no rule blurs).

Size (P5-015, user decisions 2026-12-15), in the same section and not changed by the profiles: interface scale (a zoom of the whole shell: text, icons, spacing, bars and panels) and text size (the letters only, on top of it), each chosen among 75, 100, 120 and 140 % (user 2026-12-15: a slider changed too much at once; the configuration accepts 75-200 %). The Settings content grows with them, so a larger scale fills more of a large screen.

### Bar distribution profiles

Save:

- Active widgets.
- Widget ordering.
- Widget placement.
- Bar visibility.
- Spacing and layout.

### Complete desktop profiles

Combine:

- Visual appearance.
- Bar layout.
- Enabled modules.
- Behaviour.
- Dashboard configuration.
- Other supported preferences.

## 28.2 Profile Management

Allow:

- Create.
- Rename.
- Duplicate.
- Delete.
- Switch.
- Restore defaults.

Profiles must not overwrite one another unexpectedly.

## 28.3 Activity Profiles

Example profiles:

- Gaming.
- Work.
- Study.
- Relax.

Profiles are user-defined configurations.

Implemented (P5-018, scope agreed with the user 2026-12-19): an activity profile has a name and an icon and combines, each part optional ("leave as it is"):

- A visual profile (§28.1).
- A bar layout profile (§28.1).
- A palette (a Wallust variant, §20.5).
- Do Not Disturb on or off.
- One of the user's launcher actions (§19.9), run when the profile is switched on. Its steps can open several applications, run commands or open files and addresses. Switching the profile off does not close what the action opened.

Profiles are created, renamed, duplicated, deleted and switched in Settings → Activities (up to 20). "None" puts back the visual profile, bar layout, palette and Do Not Disturb that were there before the first profile was switched on. Each part is applied through its own service, so a profile never edits those settings by itself.

Ways to switch: Settings → Activities, the launcher's quick actions ("Activity: Gaming" for each profile that is not on, "Activity: none" while one is), a step `activity:<name>` in a custom launcher action, the activity dashboard tile ("None" and the profiles as chips; 2×1, 4×1, 2×2; with no profile yet a click opens Settings → Activities) and IPC.

## 28.4 Application-based Automation

The architecture should support optional automatic profile switching based on running applications.

Examples:

- Steam activates Gaming.
- VS Code activates Development or Work.

Users configure:

- Trigger application.
- Target profile.
- Whether to restore the previous profile after the application closes.
- Rule priority.
- Enabled/disabled state.

Automatic switching must be disabled by default.

Implemented (P5-018): rules are edited in Settings → Activities → Rules (up to 30). A rule names the application (its id, matched without case and without `.desktop`; `com.valvesoftware.Steam` also matches `steam`), the profile and whether to go back when the application closes. Each rule is off until the user turns it on. While an application of an enabled rule is open, its profile is switched on; when several are open, the first rule in the list wins. With "go back", the profile from before comes back when the application closes. A manual switch while a rule is in charge wins: that rule no longer goes back when its application closes. An automatic switch never asks: a bar layout that is not saved is not replaced (logged), and the other parts are still applied.

The user must explicitly configure and enable each rule.

---

# 29. Global Shortcuts

## 29.1 Integration

Hyprland registers global shortcuts.

mao-shell provides a visual shortcut manager.

## 29.2 Management

Users can:

- View shortcuts.
- Change shortcuts.
- Detect conflicts.
- Review existing bindings.

Do not silently modify Hyprland configuration.

Show proposed changes and request authorization.

## 29.3 Suggested Initial Shortcuts

These are proposals, not final bindings:

| Action | Suggested shortcut |
|---|---|
| Launcher | Super + Space |
| mao Assistant | Super + A |
| Control Center | Super + C |
| Wallpaper selector | Super + W |
| Power menu | Super + X |
| Desktop Edit Mode | Super + Shift + E |

Inspect the actual Hyprland configuration before selecting final bindings.

Additional shortcuts may include screenshot capture, voice capture and notification history.

---

# 30. Lock Screen

## 30.1 Objective

Provide a custom lock screen experience matching mao-shell's visual identity.

Do not confuse the login manager with the session locker.

SDDM remains the login manager.

The lock screen is built in mao-shell with Quickshell's `WlSessionLock` (`Quickshell.Wayland`, the `ext-session-lock` Wayland protocol) and authenticates through `PamContext` (`Quickshell.Services.Pam`), which uses the system PAM stack (§41).

Do not implement authentication security from scratch.

hyprlock stays installed as a fallback and is not removed. Changing what triggers the lock (keybindings, hypridle) is a Hyprland configuration change and requires authorization.

## 30.2 Design

The lock screen uses one fixed design initially.

Minimalist appearance:

- Large clock.
- Date.
- Current weather.
- Current wallpaper.
- Configurable wallpaper blur.
- Password entry.
- Unlock action.
- Discreet battery and system indicators where appropriate.

No advanced layout customization in the initial version.

Implemented (P5-017, `modules/lock/`, `services/session/LockService.qml`):

- Every monitor is locked, each with the blurred, darkened background, the clock, the date, the weather, the battery when there is one, the password field (focused; Enter tries it, Escape clears it), the failures and PAM's own messages, and the keyboard layout when there are several. The blur is fixed (not yet configurable).
- Ways to lock: the power menu (first action), the dashboard's lock quick action, the global shortcut `mao-shell:lock` and IPC `lock lock`. Nothing binds the shortcut or hypridle to it: hyprlock remains the user's locker until they choose.
- Transitions (user requests, 2026-12-18), at the full motion level: each monitor is captured just before locking; the lock starts as that picture and blurs and darkens it slowly (2 s). From the desktop the bars leave first; from the power menu its buttons shrink and fade (300 ms) and the lock carries on from its blurred backdrop. After the right password the clock and field fade, the lock is released over a curtain with the same picture (raised behind the lock as soon as it locks, so it is fully drawn), and the curtain fades away over the desktop (1.5 s) while the bars slide back in. A monitor that cannot be captured within 800 ms starts from the blurred wallpaper. Below the full motion level it locks at once over the blurred wallpaper and unlocks with a short fade.

## 30.3 Security

The locking mechanism must securely prevent interaction with the desktop.

Reuse the system authentication mechanism.

The shell must never expose the desktop while authentication is pending.

Implemented: PAM uses the system `login` service in `/etc/pam.d` (its includes, and so the user's `faillock`: three failures lock the account for ten minutes). The password is handed only to PAM and cleared at once; it is never logged or kept, and there is no IPC to unlock or to type it. The session is unlocked only on PAM success. If the shell dies while locked, Hyprland keeps the session locked behind its own notice (verified with `kill -9` in a nested session); after a reload while locked, the new lock is refused while the old one still holds, so the same notice shows unless Hyprland's `misc:allow_session_lock_restore` is on (a Hyprland configuration change, not applied).

## 30.4 SDDM

SDDM remains the login manager. mao-shell has an optional theme for it (P5-036, user request 2026-12-25), installed on purpose with `mao-shell login-theme install`; nothing else of SDDM changes.

- A thin frame around the wallpaper (chosen by the user among three, 2026-12-25). Over the wallpaper, at the left with a soft shade behind: a large clock, date, user, password and messages. At the bottom right, on their own surface: session as a small icon (user request 2026-12-27), keyboard layout (with several) and suspend, restart and shut down as large icons; the icons are named above while pointed at or focused. The other monitors show the frame and wallpaper.
- The frame slides in at the start and leave after the right password. Reduced motion and blur off are respected.
- The background is the desktop's: the wallpaper, or the video itself (without sound) with a Wallpaper Engine video. Its other kinds (scenes) show their still image.
- The wallpaper, palette, fonts, scale and language follow the desktop without root. Settings → Login screen has the moving background on or off.
- If the theme cannot be loaded, SDDM shows its own plain one. `mao-shell login-theme uninstall` brings the theme from before back.

## 30.5 Boot Menu (rEFInd)

rEFInd remains the boot manager. mao-shell can give its menu the desktop's look (P5-037, user request 2026-12-24), only on purpose: Settings → Boot menu, or `mao-shell boot-theme apply`.

- Each system on its own dark plate, the chosen one with an outline in the palette's colour (chosen by the user between two, 2026-12-28), over a still image of the wallpaper in the login screen's thin frame. rEFInd shows no video and always centres the icons.
- Settings shows a preview, whether it is applied and whether the desktop has changed since. "Apply" and "Back to the one before" open a terminal that shows each change and asks for the password.
- It does not follow the desktop by itself, as writing beside rEFInd needs root.
- What starts each system is never changed: only the theme line of `refind.conf` and the icons its entries take from a theme. The lines from before stay as comments, and going back restores them.
- Without a readable rEFInd, or without ImageMagick, it says so and changes nothing.

---

# 31. Sound and Do Not Disturb

## 31.1 Interface Sounds

The only initial interface sound is an optional notification sound.

Do not add sounds for:

- Opening menus.
- Launcher interaction.
- Changing profiles.
- Widget interaction.
- Navigation.

Notification sound must be configurable and fully disableable.

Different sounds by application or priority may be considered later.

## 31.2 Do Not Disturb

Support:

- Manual enable/disable.
- Activation from bar, dashboard and Launcher.
- Scheduled hours.
- Temporary activation for a selected duration.
- Visible active-state indicator.
- Persistent configuration.

Allow configurable exceptions for applications or important notifications.

---

# 32. System Health and Diagnostics

## 32.1 Health Indicator

Display a discreet system health indicator.

Notify the user about relevant issues.

Examples:

- Required service stopped.
- Insufficient disk space.
- Repeated module failures.
- Broken integration.
- Quickshell errors.
- Problems with Hyprland or other required components.

## 32.2 Diagnostics Dashboard

Display:

- Module status.
- Detected services.
- Installed and missing dependencies.
- Recent errors.
- Quickshell version.
- mao-shell version.
- Integration status.
- Diagnostic checks.

Allow:

- Manual checks.
- Viewing logs.
- Exporting diagnostic reports.
- Restarting individual modules when feasible.

## 32.3 Safety

The health system is primarily observational.

It must not automatically restart services or change system configuration without authorization.

---

# 33. Usage Statistics

Record local usage statistics to improve the experience.

Possible information:

- Most-used applications.
- Frequently opened modules.
- Frequently used widgets.
- Frequent actions and commands.

Use statistics to improve Launcher ordering.

Provide a statistics view with configurable periods.

Allow:

- Disabling collection.
- Clearing history.
- Reviewing recorded information.

All statistics remain local.

No telemetry or external data transmission.

## 33.1 Implemented (P5-020, user decisions 2026-12-19 to 2026-12-22)

- **What is counted:** how many times each application is launched, each action is run (custom actions and the launcher's quick actions) and each panel is opened on purpose (a click, a shortcut or IPC; not when hovering a bar only shows it). Screen time: the current session's length (from login) and the time each application is in use, meaning its window has the focus and the user is not idle (5 minutes without input; idle inhibitors such as a playing video keep it active). Time with mao-shell's lock screen up is a break, never application time.
- **Periods:** this session, today, the last 7 days, the last 30 days and all.
- **Settings → Statistics:** a switch to turn collection off (nothing is recorded while it is off), the period, the session's length and time in use, the break, the applications by time, and the most launched applications, actions and panels with their counts; "Clear history", after a confirmation, empties the statistics and the launcher's own counts.
- **Digital wellbeing:** a bar widget with today's time in use beside its icon (only the icon on a vertical bar). Hovering opens its panel, and so does a click: the session's length as a heading, the session as a ring split into the two applications used most, the other applications, the break and the time without activity, with the share in use in its middle and a legend with each part's percentage and time, today's time in use and a way to Settings → Statistics. A dashboard tile shows the same in four sizes: 1×1 is the ring alone with the session's length in its middle, in at most two digits (`30m`, `1,5h`, `12h`); 2×1 and 4×1 put the ring beside the heading and the legend (two columns at 4×1); 2×2 puts the large ring over the legend. Pointing at a part of the ring or at a legend entry lights both, and the middle shows that part's share. The parts are coloured in one range from the palette: the applications in the primary colour, fading by their place, the break and no activity in neutral tones; colour never names a part alone. A click on the tile opens its subpanel in the general dashboard (user request, 2026-12-24): the same panel with a choice of this session, 7 days or 30 days; for the days, the heading and the middle of the ring are the time in use, and there is no part without activity.
- **Privacy:** kept only on this computer (`$XDG_STATE_HOME/mao-shell/statistics.json`); nothing is sent anywhere.

---

# 34. Settings Architecture

## 34.1 Centralized Configuration

Use JSON as the main configuration format.

Keep configuration separate from presentation and logic.

Configuration must be:

- Versioned.
- Validated.
- Automatically persisted.
- Organized by responsibility.

Use separate files or logical sections for modules and profiles.

## 34.2 Basic Settings

Keep common options accessible.

Examples:

- Appearance.
- Profiles.
- Bars and widgets.
- Notifications.
- Sound.
- Shortcuts.
- Language.
- Accessibility.
- Wallpaper.
- Palettes.

The window lists its sections in three groups (General, Desktop, Widgets), shows each section under a header with its icon, and each setting as a card; short exclusive choices are joined segments (P5-012, user decision 2026-12-15).

## 34.3 Advanced Settings

Include:

- Detailed module configuration.
- System service integrations.
- Per-application window rules.
- Automations.
- Custom commands.
- Diagnostics.
- Logs.
- Maintenance.
- Backup management.
- Import/export.

## 34.4 Auto-save

Preferences should be saved automatically.

Avoid requiring users to manually save every change.

## 34.5 Profiles

Support visual, bar distribution and complete desktop profiles.

## 34.6 Backup and Restore

Provide:

- Automatic periodic backups.
- Backup before important changes.
- Configuration history.
- Restore previous versions.
- Import/export JSON.
- Backup before importing.
- Validation before restoration.

Allow configuring the maximum number of stored backups.

## 34.7 Theme Configuration

Allow:

- Wallust automatic palette, or one of its variants (§8.3).
- Per-module colour overrides.
- Colour of the bar icons (Settings → Icons): the wallpaper's accent (default), primary, secondary or text; status icons (updates, warnings) keep their own colours, and high contrast keeps them in the text colour (2026-12-09).
- Transparency.
- Blur.
- Corners.
- Borders.
- Shadows.
- Animations.
- Spacing.
- Density.

## 34.8 Accessibility Configuration

Provide:

- Compact.
- Normal.
- Enlarged.
- Independent font scaling.
- Independent element scaling.
- High contrast.
- Reduced motion.
- Disabled animations.

## 34.9 Internationalization

Initial languages:

- Spanish.
- English.

Behaviour:

1. Detect system language.
2. Use it if supported.
3. If unsupported, use Spanish.
4. Allow manual selection.
5. Persist user preference.

Keep text separate from QML.

Use JSON translation files loaded through the configuration service. Compiled translation formats are not used (AGENTS §18).

Support locale-aware dates, times and regional formatting.

Architecture must allow future languages.

---

# 35. Installation and Maintenance

## 35.1 Scripts

Provide:

- `install.sh`
- `uninstall.sh`
- `update.sh`
- `check.sh`

## 35.2 Installation Principles

- User-scope installation by default.
- Avoid unnecessary root access.
- Create backups before important changes.
- Never silently overwrite Hyprland configuration.
- Safe and idempotent.
- Dependency and capability checks.
- Useful dry-run support.
- Validate before activation.
- Avoid inconsistent states after failure.

## 35.3 First-run Setup Assistant

The first-run assistant runs entirely in the terminal.

It must:

1. Check dependencies.
2. Detect services.
3. Detect hardware and integrations.
4. Select an initial visual profile.
5. Configure weather location.
6. Review shortcuts.
7. Generate initial configuration.
8. Validate before activation.

## 35.4 Re-running Setup

The assistant can be executed again later.

It should be accessible through advanced settings.

Allow:

- Full setup review.
- Selective integration checks.
- Hardware re-detection.
- Dependency checks.
- Configuration review.

Before modifying existing settings, show the planned changes and request authorization.

## 35.5 Development Mode

Development mode should provide:

- Detailed logs.
- Fast reload.
- Debugging support.
- Development-specific checks.

## 35.6 Production Mode

Production mode should provide:

- Normal session startup.
- Stable behaviour.
- Restrained logs.
- No unnecessary debugging overhead.

## 35.7 Startup

mao-shell should eventually start automatically with Hyprland.

During development, it runs manually.

Do not enable automatic startup until validated.

Avoid duplicate instances.

Keep Waybar and Rofi available until migration is approved.

## 35.8 Shell Updates

Check for new mao-shell versions every 24 hours.

When a new version is available:

- Show a discreet notification.
- Display installed version.
- Display available version.
- Show changelog.
- Provide version history.
- Allow manual update.

Never automatically download or install shell updates.

## 35.9 Safe Update Process

Before updating:

1. Create a backup.
2. Preserve user configuration.
3. Validate dependencies.
4. Validate updated files.
5. Track installed version.
6. Provide rollback if update fails.

OS package updates are separate and checked every three hours.

---

# 36. Migration Strategy

The existing desktop environment must remain usable throughout development.

Migration should be gradual:

1. Develop mao-shell independently.
2. Run it manually alongside existing components.
3. Test modules individually.
4. Validate system integrations.
5. Test multi-monitor behaviour.
6. Enable startup only after validation.
7. Replace existing components progressively.
8. Preserve a rollback path.

Never uninstall Waybar or Rofi automatically.

---

# 37. Pending Technical Decisions

The following details must be investigated or selected during implementation.

They should not block the initial architectural work. Decisions already taken are recorded in §41 and are no longer pending.

## Weather
- Exact dashboard layout.
- Refresh interval.
- Cache lifetime and storage.

## Updates
- Exact official repository and AUR check implementation.
- Reliable metadata sources.

## Launcher
- File type filtering and metadata.
- Calculator edge cases.
- Interactive and long-running command behaviour.
- Contents of the command-mode allow-list (§19.5).

## Wallpapers
- Invalid image handling.
- Thumbnail cache implementation.

## Dashboards
- Exact contextual dashboard content.
- Exact Control Center subpanel hierarchy.
- Native system settings shortcuts.

## Notifications
- Priority classification.
- Exact expansion behaviour.
- Migration from dunst (stopping it and disabling its autostart, with authorization).

## System integration
- Hardware metrics source.
- Existing Hyprland configuration.

Network (NetworkManager), audio (PipeWire/WirePlumber) and Bluetooth (BlueZ) are installed (TASKS P0-001); the integration method for each is chosen in Phase 3.

## Focus and Wayland
- Focus restoration.
- Reserved areas.
- Surface interaction.
- Lock screen integration.
- Multi-monitor behaviour.

## Assistant
- Actual backend connection.
- Authentication.
- API transport.
- Transcription engine.

## Profiles and automation
- Exact automation rule structure.
- Conflict resolution.
- Profile restoration behaviour.

---

# 38. Acceptance Criteria

The implementation is considered successful when the following requirements are met.

## Core architecture
1. The project runs on Arch Linux, Wayland, Hyprland and Quickshell.
2. Modules are independently organized.
3. Module failures do not bring down the entire shell.
4. Services are reused rather than duplicated.
5. The shell supports development and production modes.
6. Configuration is persistent and versioned.

## Perimeter bars
7. Four perimeter bars are available.
8. All bars are enabled by default.
9. Bars support independent visibility settings.
10. Bar dimensions remain fixed.
11. Cursor-reactive animation is configurable.
12. Widgets can move between bars.
13. Widgets can be reordered.
14. Desktop Edit Mode provides editing controls.
15. Layout profiles can be saved and restored.
16. Multi-monitor support works.
17. Workspaces and active windows are monitor-aware.
18. Scaling and fractional scaling are respected.

## Panels and dashboards
19. Panels extend inward from perimeter bars.
20. Panels use consistent animations and visual language.
21. Escape closes active panels.
22. Clicking outside closes active panels.
23. Hover dashboards do not trigger actions.
24. The pointer can move from triggers into dashboards.
25. Main views share panel infrastructure.
26. Subpanels support back navigation.
27. Maximum two subpanels can coexist.
28. Opening a third closes the oldest.
29. Panel state is preserved where feasible.

## Visual identity
30. Wallust palette integration works.
31. Wallust variants of the wallpaper can be previewed and chosen (§8.3).
32. Per-module visual overrides are supported.
33. Blur and transparency are configurable.
34. Reduced-motion mode is supported.
35. High contrast is supported.
36. Iconography is consistent.
37. The shell retains its distinctive asymmetric design.

## Monitoring and integrations
38. CPU, RAM and GPU indicators show real values.
39. Detailed monitoring displays supported temperatures and sensors.
40. Audio and microphone states are accurate.
41. Audio devices can be selected.
42. Network information reflects the actual connection.
43. Bluetooth devices can be inspected and managed.
44. Unsupported hardware features are hidden.
45. Battery information is conditional on hardware availability.

## Audio and media
46. The audio visualizer reacts to system-wide output.
47. The visualizer can be disabled independently.
48. MPRIS-compatible media players are supported.
49. Multiple active media players can be selected.
50. Media controls and visualizer work simultaneously.

## Launcher
51. Applications appear immediately.
52. Applications are ordered using local usage statistics.
53. Live filtering works.
54. File search includes hidden files.
55. File search supports fuzzy matching.
56. Calculator mode has a dedicated interface.
57. Calculator errors do not close the Launcher.
58. Command mode displays stdout, stderr and exit status.
59. Command history works within the session.
60. Global search includes local settings and actions.
61. Web search is excluded.
62. Quick actions use appropriate authorization.
63. Custom commands can be created and executed.

## Dashboard
64. General dashboard and Control Center share panel infrastructure.
65. Navigation remains consistent.
66. Quick actions are available.
67. Unsupported hardware blocks are hidden.
68. Brightness controls appear when supported.
69. System settings open appropriate native applications.

## Notifications and tray
70. Notifications appear from the bottom of the right bar.
71. Notifications are grouped by application.
72. Cards can expand.
73. Notification timing follows configured priorities.
74. Hover pauses notification timers.
75. Notification history lasts seven days.
76. Notification indicator remains accessible.
77. System Tray supports compatible applications.

## Wallpapers, screenshots and files
78. Wallpaper selector recursively scans its configured directory.
79. Thumbnails are persistently cached.
80. One click applies wallpaper to all monitors.
81. Wallust updates after wallpaper changes.
82. Screenshot integration reuses the existing tool.
83. Screenshot destination is configurable.
84. Screenshot folder has a dashboard shortcut.
85. Recent files and trash can be accessed from the dashboard.

## Clipboard
86. Clipboard history supports text and images.
87. Search and preview work.
88. Entries can be copied again.
89. History can be cleared or disabled.
90. Clipboard history remains local.

## Assistant
91. mao Assistant frontend works independently of a real backend.
92. Conversation history persists.
93. Text input works.
94. Voice transcription works as input-only functionality.
95. Transcriptions appear in conversation history.
96. Capture can be stopped or cancelled.
97. Backend architecture is replaceable.
98. Answers can be read aloud, and this can be turned off.

## Profiles and automation
99. Visual profiles can be saved.
100. Bar distribution profiles can be saved.
101. Complete desktop profiles can be saved.
102. Profiles can be duplicated and restored.
103. Automatic profile switching is disabled by default.
104. User-configured application rules can activate profiles.

## Lock screen and power
105. Lock screen uses a secure existing Wayland-compatible mechanism.
106. Lock screen displays clock, date and weather.
107. Lock screen has one initial fixed design.
108. Reboot and shutdown require confirmation.
109. Suspend executes directly.
110. Lock screen is separate from the power menu.

## Settings, maintenance and diagnostics
111. Basic and advanced settings are separated.
112. Configuration is automatically persisted.
113. Backups can be created and restored.
114. Import validates configuration.
115. First-run setup can be executed again.
116. Diagnostics display module and service status.
117. System health warnings are available.
118. Usage statistics remain local.
119. Shell update checks run every 24 hours.
120. Changelog is displayed before manual updates.
121. Updates include backup and rollback.
122. OS update checks run every three hours.
123. No automatic package installation occurs.
124. Spanish and English are supported.
125. System language detection works.
126. Accessibility features are available.
127. Shortcuts can be consulted in the shortcut manager (§29) and are documented in `README.md`.

---

# 39. Instructions for the Coding Agent

The agent must follow these rules throughout development.

## Before implementation

1. Read this specification completely.
2. Read `AGENTS.md`.
3. Inspect the existing system.
4. Inspect the installed Quickshell version and available APIs.
5. Inspect the existing Hyprland configuration.
6. Detect installed services and relevant applications.
7. Identify existing infrastructure that should be reused.
8. Report relevant findings before making significant architectural decisions.

## During implementation

1. Work incrementally.
2. Implement one logical module or feature at a time.
3. Preserve existing working functionality.
4. Separate presentation from logic.
5. Avoid hardcoded system assumptions.
6. Avoid unnecessary dependencies.
7. Do not duplicate existing system services.
8. Use actual system state.
9. Validate APIs before using them.
10. Keep configuration backward-compatible when possible.
11. Handle missing capabilities gracefully.
12. Add useful error handling.
13. Test changes before considering a module complete.

## System modifications

Never silently:

- Overwrite Hyprland configuration.
- Disable existing services.
- Uninstall existing applications.
- Replace existing notification daemons.
- Change system-wide configuration.
- Execute destructive operations.

Show planned modifications and request authorization.

## Completion reports

After completing each development stage, report:

- What was implemented.
- Files created or modified.
- Dependencies required.
- System integrations used.
- Tests performed.
- Known limitations.
- Remaining work.

Do not claim functionality is complete without testing it.

## Source of truth

This document defines the functional and architectural requirements of mao-shell.

If an implementation decision conflicts with this specification, explain the conflict before changing the design.

Implementation details may evolve as technical constraints are discovered, but existing functional decisions must not be discarded silently.

---

# 40. Final Project Direction

mao-shell should become a coherent, expressive and modular desktop shell rather than a collection of independent widgets.

Its defining characteristics are:

- A distinctive four-sided perimeter interface.
- Organic and asymmetric visual composition.
- Minimal everyday interaction.
- Powerful contextual dashboards.
- Deep integration with the Linux desktop.
- Flexible configuration and profiles.
- Safe system interaction.
- Modular architecture.
- Incremental and verifiable development.

The first priority is to build a reliable visual and architectural foundation.

Advanced functionality should be added progressively without compromising the shell's performance, stability or identity.

---

# 41. Recorded Decisions

| Topic | Decision |
|---|---|
| Wallust trigger | The existing wallpaper-change script runs Wallust at the same moment the wallpaper changes (§8.2). |
| Wallust palette source | A mao-shell JSON template: one entry added to `wallust.toml` with a backup and authorization. It is the only change allowed to Wallust's configuration (AGENTS §7, TASKS P1-005). |
| Colour appearance | Dark only, derived from Wallust and the wallpaper. No light mode is required (DESIGN_PATTERNS §1). |
| Notification daemon | mao-shell replaces dunst, using Quickshell's `NotificationServer`. Stopping dunst requires authorization when it happens (§22.1). |
| Screenshot tool | flameshot (§24.1). |
| Clipboard manager | cliphist, installed, with `wl-clipboard` (installed, TASKS P0-001) (§26.2). |
| Versioning | SemVer (`MAJOR.MINOR.PATCH`). Development versions are `0.x.y`. `1.0.0` is the first stable release after Phase 7 (Reliability). The version lives in a single `VERSION` file (§35.8). |
| Version source | The GitHub repository `git@github.com:MarcAriasOrtiz/mao-shell.git`, using release tags `vX.Y.Z` on `main`. The 24-hour check reads the latest tag (§35.8). Development happens on `develop` (DESIGN_PATTERNS §21.4). |
| AUR helper and updates | yay. The check runs without root; applying updates requires root and is started by the user in a terminal (§17). |
| Update check interval | Every 24 hours for mao-shell versions (§35.8). OS checks remain every 3 hours (§17.4). |
| Weather providers | ipwho.is over HTTPS for IP geolocation (2026-12-04; replaces ip-api.com, whose free endpoint is plain HTTP only). Open-Meteo by default for weather, and the user can switch to another provider (2026-12-02; §16.3–16.4). Refresh every 30 minutes; data is stale after 1 hour (2026-12-04). |
| Icons | Our own SVG set in `assets/icons/`, coloured by the theme (2026-12-02; §8.7). |
| Wallpaper apply | `awww` and the Wallust script, without updating rEFInd or SDDM for now (2026-12-02; §20.3). |
| Weather geolocation | Automatic IP geolocation enabled by default, and the user can disable it (§16.4). |
| Lock screen | Built in mao-shell with `WlSessionLock` and `PamContext`. Chosen over hyprlock because it shares the theme, weather and config services and keeps the design inside the repository instead of in `~/.config/hypr/`. hyprlock remains as a fallback (§30). |
| Translations | JSON files loaded through the configuration service (§34.9). |
| Audio visualizer | Native Quickshell PipeWire first; CAVA only if native capture is insufficient (§12.3). |
| Command mode | Only commands in an explicit allow-list may run (§19.5). |
| Hyprland configuration | mao-shell may generate changes. Each change is shown for authorization and backed up before it is applied (§3.5, §9 of AGENTS.md). |
| Development order | Core system integrations come before the Launcher, aligned with ROADMAP Phase 3 and Phase 4 (§2.1). |
| Development path | Run from the repository during development. Releases are installed apart, in `~/.local/share/mao-shell/releases/X.Y.Z` with a `current` link, so that an update changes everything at once and can be undone (user decision, 2026-12-24; before, `~/.config/quickshell/mao-shell/` was planned) (§4). |
| Evidence storage | Outside the repository in `~/.local/share/mao-shell/evidence/` (DESIGN_PATTERNS §20). |
| Quickshell | 0.3.2 installed. APIs are verified against this version (AGENTS §6). |
| Licence | MIT (`LICENSE`). |

Still pending: performance budgets, which are set by measurement in Phase 7 and not invented in advance (project-validation §12.2).

---

# 42. Disk Cleanup

Requested by the user on 2026-12-02. Brought forward from Phase 7 (user decision 2026-12-28): `TASKS.md` P7-001.

The look (user decision, 2026-12-28, first of two): a dashboard subpanel with the space that can be freed as a number, the whole disk as a thin bar, the map with only what can be freed, and the categories by level under it. Nothing is chosen when it opens.

Find and free disk space, visually and safely:

- Application caches, logs, temporary files, trash and thumbnails.
- pacman and yay caches, and orphaned packages.
- Large files in the home directory.

Presentation:

- A map of small squares, coloured by file type or location, showing what uses the disk.
- Each category shows its size and content before anything is removed.
- The map is live and uses the palette's colours; hovering a category or a file lights up its squares (user decision, 2026-12-23).
- While cleaning, the squares of what is removed disappear and a counter shows the space freed so far; with reduced motion they change without animation.
- A dashboard tile and a bar widget show the space used and what could be freed, and open the cleanup.
- A history of past cleanups: date, categories and space freed.

Levels (user decision, 2026-12-23), each including its own selection and confirmation:

- Safe: what is made again by itself (caches, thumbnails, old logs, temporary files).
- Deep: package caches, orphaned packages and the trash.
- Large files: a list to choose from by hand, never preselected. Those of more than 100 MB in the home, without hidden folders (they hold the data of applications) and without links; one that is open is left alone. The panel says that the space is freed when the trash is emptied.

Safety:

- Nothing is removed without an explicit selection and confirmation.
- Personal files go to the trash instead of being deleted.
- Files in use, configuration and user data are never selected automatically.
- Operations that need root run only in a terminal that the user opens.
- The freed space is measured, not estimated, once the cleanup ends.
