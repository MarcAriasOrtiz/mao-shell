# Design Patterns — mao-shell

This document defines the architectural patterns, coding conventions, and implementation rules that every module and service in mao-shell must follow.

Its purpose is to keep the codebase modular, consistent, maintainable, efficient, and predictable as the shell grows.

These rules apply to all new code and modifications to existing code.

---

## 1. Centralized Theme System

All visual design tokens must be managed centrally through `services/theme/`.

Modules and reusable components consume theme values. They must not independently define global colors, spacing scales, typography, radii, or animation standards.

### Theme responsibilities

The theme system provides semantic tokens for:

**Colors**
- `surface`, `surfaceElevated`, `surfaceHovered`
- `primary`, `secondary`, `accent`
- `text`, `textMuted`, `textDisabled`
- `border`, `borderFocused`
- `success`, `warning`, `error`, `info`
- Overlay and scrim colors

**Spacing**
- `spacing`
- `spacingSm`
- `spacingMd`
- `spacingLg`
- `spacingXl`

**Shape**
- `radius`
- `radiusSm`
- `radiusLg`
- `radiusPill`
- `focusRingWidth`

**Shell geometry**
- `barThickness` (left, right and bottom bars)
- `barThicknessTop`
- `barIndicatorThickness` (the line an auto-hide bar leaves on screen)

**Typography**
- `font`
- `fontMono`
- `fontHeading`, `headingWeight` (600)
- `textSizeDisplay` (28 px before the scales)
- `font`, `fontHeading` and `fontMono` come from the `fonts.*` settings ("" = the system's `sans-serif` and `monospace`; headings follow the interface font).
- `textSize`
- `textSizeSm`
- `textSizeLg`
- `textSizeXl`
- `iconSize` (base of `Icon` sizes)

**Scale** (P5-015)
- `uiScale`, `textScale`: the interface and text scales as factors (Settings → Appearance → Size). Spacing, radii, bar thickness and `iconSize` follow `uiScale`; text sizes follow both. A fixed pixel size that is not a token is written as `Math.round(N * ThemeService.uiScale)`; sizes derived from `textSize` follow the text scale too.

**Animation**
- `duration`
- `durationFast`
- `durationNormal`
- `durationSlow`
- `easing`
- `motion`, `moving`, `fadeDuration`, `elasticOvershoot`, `spring`, `damping`, `staggerDelay`, `easingElastic`, `easingExit` (P5-001)

**Opacity and effects**
- Surface opacity
- Overlay opacity
- Disabled opacity
- Blur and elevation parameters where supported

### Rules

- Wallust is the default source for dynamic wallpaper-derived colors.
- Wallust colors must be mapped to semantic theme roles before being consumed by UI components.
- A documented static palette must be available as a fallback.
- Components must react to theme changes without requiring a shell restart whenever technically possible.
- The dark appearance is the only required appearance. It is derived from Wallust and the wallpaper. Any future appearance must use the same semantic roles.
- Accessibility modes must be able to override relevant theme values.
- Reduced transparency and high-contrast modes must be supported where practical.

Avoid hardcoded visual values such as arbitrary hexadecimal colors or duplicated spacing and radius values.

Small local layout values are acceptable when they are genuinely component-specific and do not represent a reusable design token.

If a visual value becomes shared or repeated, promote it to the theme system.

### Implementation (`services/theme/`)

- **Access:** `ThemeService` (`import qs.services.theme`) exposes every token above as a read-only property, for example `ThemeService.surface`, `ThemeService.spacingMd` or `ThemeService.durationNormal`. `easing` is `Easing.OutCubic`, and the overlay and scrim colours are `overlay` and `scrim`. Components bind to these properties and never copy their values.
- **Palette source:**
  - Colours are always computed from a raw palette with Wallust's shape (`background`, `foreground`, `color0`–`color15`).
  - The Wallust palette is read from `$XDG_CACHE_HOME/mao-shell/wallust.json`, the file Wallust writes through the mao-shell template (§6). It is watched, so a new wallpaper palette applies live.
  - If the file is missing, the fallback palette is used and the status stays `ready`. If it is invalid, the fallback palette is used and the status is `degraded`.
  - The fallback palette is `FALLBACK_PALETTE` in `services/theme/themeLogic.js`, the only place literal colours exist.
  - `paletteSource` (`"wallust"` or `"fallback"`) says which palette is in use.
  - The service creates the `$XDG_CACHE_HOME/mao-shell/` directory at startup (`mkdir -p`), because a file can only be watched while its directory exists.
- **Motion levels** (P5-001, `COMPONENT_SPECS.md` §8.8): `motion` is `full`, `reduced` (setting `accessibility.reducedMotion`) or `off` (`accessibility.animations` false). Below `full`, movement durations, the elastic overshoot and the stagger delay are 0, so nothing moves; with `reduced`, fades keep a short `fadeDuration`; with `off`, everything is instant. `moving` is true only at `full`.
  - Animations use the types in `components/motion/` instead of their own durations: `MoveAnimation` (position, size, scale; `speed` fast, normal or slow), `FadeAnimation` (opacity), `ColorFade` (colours), `ElasticAnimation` (an entrance that overshoots and settles) and `SpringFollow` (a spring that follows a moving target; its `Behavior` is enabled only while `ThemeService.moving`, since a spring cannot be made instant). `SmoothNumber` (P5-003) shows a number that rolls to its new value (`target` in, `value` out; `running: root.visible` so a hidden widget does not animate). `Openness` (P5-004) is how open a panel is: elastic when opening (it may pass 1 and settle, so a shape grows past its size), quicker and accelerating when closing, instant below the full level; `PanelHost` and `SurfaceWindow` use it. A widget panel is not a separate shape: `BarFrame` draws it as a tab in the desktop hole's border (`barLogic.panelGeometry`, `panelTab`, `tabOutline`), so it grows out of the hover swelling and joins the bars with fillets, reaching a side bar when it ends within `PANEL_SNAP` px of it. Panel content is revealed from the bar outward (lateral views from the top down) by `assets/shaders/reveal.frag` on the content's layer, enabled only while the reveal runs, so content takes input at once and costs nothing afterwards. Positioners use `move` transitions only: an interrupted `add` transition can leave an item half faded, so items animate their own entrance (as `WidgetHost` does).
  - **Shaders** (`assets/shaders/`): GLSL 440 sources (`*.frag`) are compiled by hand with `qsb --qt6 -o <name>.frag.qsb <name>.frag` and both files are committed; `scripts/check.sh` (`shaders`) recompiles each one and fails when the committed `.qsb` differs. `qsb` (qt6-shadertools) is needed only to change a shader, not to run the shell.
- **Visual profiles** (P5-013, `COMPONENT_SPECS.md` §28.1, `appearanceLogic.js`): `appearance` = `{ profile, custom }` in the configuration; `ThemeService.profile` and `ThemeService.appearance` (values in effect: `opacity`, `blur`, `cards`, `density`, `motion`) feed `buildTokens`: `surfaceOpacity`, `blurEnabled`, compact density (spacing ×0.75, bar thickness ×0.85), `quick` motion (durations ×0.6) and `reduced` motion (the level drops to `reduced`). Accessibility wins: high contrast stays opaque without blur, and animations off stay off. `ThemeService.cards` is the dashboard's default card. The settings paths `appearance.profile` and `appearance.<detail>` are not configuration paths: `SettingsService` turns them into `appearance.*` changes (`choose`, `customize`: a detail makes the profile Custom with the values in effect), saved with `setAll`. Blur off moves `BarFrame`'s layers to the namespace `mao-shell-plain`, which no rule matches; a layer's namespace is fixed once shown, so `Bar.qml` makes the frame again (LazyLoader) when `blurEnabled` changes. Configuration version 4 moved `dashboard.background` into `appearance` (`appearanceLogic.fromDashboardBackground`, `.v3.bak` backup).
- **Transitions:**
  - Every colour change, including a new palette or an accessibility toggle, blends from the colours on screen to the new ones over `durationSlow` with `easing`.
  - Below the full motion level the duration is 0 and the change is immediate.
  - `qs ipc call theme targetColor <role>` returns the final colour, ignoring a running transition.
- **Mapping:**
  - `surface` is `background`; elevated, hovered and border colours are blends of `background` and `foreground`.
  - `primary` is `color12` and `secondary` is `color10`. `accent` is the most saturated of `color9`–`color14`.
  - `success`, `warning`, `error` and `info` are the palette colours closest to green (130°), amber (40°), red (355°) and blue (210°).
- **Contrast** is guaranteed against `surface`: text and muted text reach 4.5:1, and indicator colours reach 3:1. A colour that falls short is blended towards `foreground` until it reaches the threshold.
- **Accessibility** (from `ConfigService`, applied live):
  - `accessibility.reducedMotion` sets every duration to 0.
  - `accessibility.highContrast` makes muted text and borders equal to `text`, sets surfaces opaque and disables blur.
- **Values:** the non-colour values are initial values, refined in Phase 5.
- **IPC:** `qs ipc call theme get <token>|status`.
- **Icons** (`IconService.qml`, logic in `iconOverrideLogic.js`):
  - The base icons in `assets/icons/` are never changed. `$XDG_CONFIG_HOME/mao-shell/icons/<name>.svg` replaces a base icon, live.
  - A file that is not a plain drawing (not an SVG, with scripts, or with references to other files) is ignored with a warning.
  - Going back never deletes the user's files: `icons.custom` `false` uses the base icons everywhere, and `icons.base` lists names that keep the base icon.
  - IPC: `qs ipc call icons list|source|reset <name>|restore <name>|resetAll <bool>|reload`. `reload` is needed when the directory is created while the shell runs.

---

## 2. Reusable QML Component Library

The `components/` directory contains reusable visual components.

Modules must reuse these components rather than repeatedly implementing the same visual patterns.

### Component organization

```text
components/
├── buttons/
├── cards/
├── panels/
├── popups/
├── icons/
├── inputs/
├── indicators/
├── controls/
├── layouts/
└── text/
```

Examples include:

- Primary, secondary, icon, and toggle buttons.
- Surface containers and cards.
- Popup windows, menus, and dialogs.
- Icon wrappers and symbolic assets.
- Text inputs and search fields.
- Status indicators and badges.
- Sliders, circular controls, and switches.
- Common layout primitives.
- Themed text.

### Rules

- Components must have clear responsibilities and predictable interfaces.
- Prefer composition over large components with many unrelated responsibilities.
- Visual properties must consume centralized theme tokens.
- Interactive components must support keyboard navigation and focus handling.
- Accessibility labels and appropriate interaction states must be provided.
- Components must expose configurable properties rather than relying on module-specific assumptions.
- Avoid excessive abstraction: a component should be reusable or meaningfully simplify the code.

Components must not depend on the internal implementation of a particular module.

### Implemented components

Components bind to `ThemeService` directly (`import qs.services.theme`, §1). Each file documents its properties in its header comment.

| Component | Import | Purpose |
|---|---|---|
| `Surface` | `qs.components.panels` | Themed container: `surface` or `surfaceElevated` (`elevated`), optional hairline `border` (`bordered`), optional `surfaceOpacity` on the background only (`translucent`), `radius` and a `padding` inset (default `spacingMd`). Without an explicit size it wraps its children's bounding box. |
| `ActionButton` | `qs.components.buttons` | Push button: `text`, `emphasized` (primary outline, bold label), `busy` (ignores input, shows "…" until the action is confirmed), `enabled`. Signal `clicked()` comes from a pointer click or Enter/Return/Space while focused, and Tab takes focus. States are not shown by colour alone: hover adds an outline, a press moves the label down 1 px, focus draws the `FocusRing`, and a disabled button is dimmed with `disabledOpacity`. The label always uses text colours, whose contrast is guaranteed. State logic is in `buttonLogic.js`. |
| `OptionRow` | `qs.components.buttons` | One choice of a short exclusive list: `text`, `detail`, `selected` (check mark and bold). Signal `clicked()`; the owner changes `selected`. |
| `SegmentedChoice` | `qs.components.buttons` | A short exclusive choice as joined segments: `options` [{ value, text }], `selected`, `label`; the selected one filled with `primary`, check mark and bold. Left/Right, Home/End choose. Signal `chosen(value)`; `fits` says whether the row fits its width. |
| `IconButton` | `qs.components.buttons` | Icon button with optional caption: `icon`, `iconSize`, `text`, `label`, `selected` (filled, edge mark and bold caption). `hoverStyle: false` with `pointed()` lets the pointer move the focus instead of adding a second highlight. Signals `clicked()`, `pointed()`. |
| `OverlayHost`, `LateralPanel` | `qs.components.panels` | Main surfaces opened through `PanelService`; see "Surfaces" in §21. |
| `FocusRing` | `qs.components.controls` | The single focus indicator: a `borderFocused` outline, `focusRingWidth` thick, just outside its parent. Every interactive component uses it (`shown: activeFocus`). It is drawn only while `FocusService.keyboard` (`qs.services.focus`) is true, like `:focus-visible`: a pointer press in any mao-shell window hides it, and the focus moving more than 400 ms after a press or release (Tab, arrow keys, a shortcut that opens a surface) shows it again. `always: true` keeps it after a click, for text inputs. Each window holds one `FocusWatch` (a passive `PointHandler` and `Window.activeFocusItem`), and other focus highlights (rows, list marks) also follow `FocusService.keyboard`. |
| `TextLabel` | `qs.components.text` | Themed `Text`: `size` (`sm`, `normal`, `lg`, `xl`, `display`), `tone` (`normal`, `muted`, `disabled`), `mono` (`fontMono` with tabular numerals) and `heading` (`fontHeading` at `headingWeight`, for titles: `display` for the Settings section and the dashboard greeting, `xl` for panel and dialog titles). Plain text and right elision by default. Unknown variants fall back to `normal` with a warning. Only tones with guaranteed text contrast are offered. |
| `Icon` | `qs.components.icons` | Icon from `assets/icons/`: `name`, `size` (relative to the text size; `md` in the bars), `tone` (theme colours) and `label` (accessible name; empty for decorative icons). Names are in `iconLogic.js`, each with a 24x24 SVG. Only the shape is used and the theme gives the colour. State variants are separate icons. |
| `Toggle` | `qs.components.controls` | On/off switch: `checked` (reported state), `busy`, `text` or `label`; on, its track is filled with `primary` and the knob shows a check mark. Signal `requested(value)`. |
| `Slider`, `Dial` | `qs.components.controls` | Value 0..1 on the shared `RangeInput`: `value` (reported), `step`, `precision`, `label`. Signal `requested(value)`, repeated while dragging, and `committed(value)`, once at the end. An outline shows the requested value during a drag. Logic in `rangeLogic.js`. |
| `Meter` | `qs.components.indicators` | Read-only level bar: `value` 0..1, `vertical`, `label`, `highAt` (from there the fill uses `warning`), `animated`. |
| `TextField` | `qs.components.inputs` | Single-line input: `text`, `placeholder`, `icon`, `secret`, `error`. Signals `accepted()` and `edited()`. |
| `ScrollList` | `qs.components.layouts` | List with keyboard selection, position bar and `emptyText`, `showCurrent`. Signal `activated(index)`. |

Controls never change the state they show: they emit `requested` and follow the value the owning service reports.

Further interactive primitives are added when a feature needs them.

---

## 3. Module Independence

Each feature under `modules/` must be independently understandable, maintainable, and testable.

A module owns its presentation, feature-specific state, and local business rules.

### Rules

- Modules must declare their dependencies explicitly.
- Modules may consume shared services and reusable components.
- Modules must not access the private implementation details of other modules.
- Modules must not import internal files from unrelated modules to reuse functionality.
- Shared functionality belongs in `components/` or `services/`.
- Optional modules must be possible to disable without breaking unrelated functionality.
- A failure in one module must not unnecessarily terminate the entire shell.

### Module communication

When modules need to communicate, use explicit interfaces, shared services, or well-defined signals.

Avoid hidden dependencies, direct manipulation of another module's internal state, and circular imports.

For example, a media widget should consume the shared media service rather than accessing the internal state of another media-related module.

---

## 4. Separation of Concerns

The project follows a clear separation between presentation, business logic, system integration, and configuration.

| Layer | Responsibility | Location |
|---|---|---|
| Shell infrastructure | Module loading and failure isolation, shared command runner | `core/` |
| UI presentation | QML views, layouts, animations | `modules/`, `components/` |
| Feature logic | Feature-specific state and rules | `modules/` |
| Shared services | Reusable application and system state | `services/` |
| System integration | Hyprland, audio, network, Bluetooth, etc. | `services/` |
| Theme management | Visual tokens and Wallust integration | `services/theme/` |
| Configuration | Defaults, validation, persistence | `services/config/`, `config/` |
| Assets | Icons, fonts, images and other resources | `assets/` |

### Rules

- QML components should primarily describe presentation and interaction.
- Business rules should not be unnecessarily embedded in visual components.
- System integration must be handled through services.
- File access, D-Bus communication, process execution, and configuration persistence must not be scattered throughout the UI.
- Shared state must have a clearly defined owner.
- Services must expose clean interfaces instead of leaking implementation details.

Avoid creating unnecessary layers for trivial functionality. Architecture should remain understandable and proportional to the problem.

---

## 5. Centralized Configuration Management

Persistent configuration must be managed through a shared configuration service.

Modules must not independently read and write configuration files.

### Responsibilities

The configuration service manages:

- Default configuration values.
- User overrides.
- Configuration validation.
- Persistence and serialization.
- Version tracking.
- Configuration migrations.
- Backup and restoration.
- Runtime configuration updates.
- Import and export.

### Rules

- Use JSON for persistent configuration unless a concrete requirement justifies another format.
- Separate configuration by responsibility or module where appropriate.
- Preserve user settings when defaults or application versions change.
- Validate imported or externally modified configuration before applying it.
- Invalid configuration must not crash the shell.
- Provide safe fallback values.
- Save changes through the centralized service.
- Avoid unnecessary disk writes.
- Support automatic persistence of user preferences.

Configuration changes should propagate to affected modules without requiring a full shell restart whenever possible.

### Implementation (`services/config/`)

- **Files:**
  - `config/defaults.json` in the repository holds every setting with its default value. It doubles as the schema.
  - User overrides live in `$XDG_CONFIG_HOME/mao-shell/config.json` (default `~/.config/mao-shell/config.json`), outside the code directory. The file holds only the settings the user changed, plus `version`.
- **API:**
  - `ConfigService` (`import qs.services.config`) exposes `values` (merged, read-only), `get(path)`, `set(path, value)`, `setAll([{ path, value }])` (several settings at once, all or none, one rebuild), `defaultValue(path)`, `status` and `errorString`.
  - Paths are dotted (`accessibility.reducedMotion`). `set()` returns `""` or the reason for rejecting the change.
  - Only settings defined in the defaults can be set, with the same type as the default. Groups cannot be set as a whole.
- **Validation:**
  - Per key, by type against the defaults. A value with the wrong type falls back to the default and the service becomes `degraded`, while valid sibling keys are kept.
  - Unknown keys are ignored but kept in the file.
- **Unreadable files:** if the user file is corrupt, from a newer version, or has no migration path, the service uses the defaults, reports `degraded`, and refuses `set()`, so that file is never overwritten.
- **Writes:**
  - Debounced (300 ms) and atomic.
  - The file and its directory are created only when a setting is first changed.
  - External edits to the file are picked up at runtime.
- **Versions and migrations:**
  - `currentVersion` in the service must match `version` in the defaults.
  - Migrations map version `n` to `n+1` (`ConfigService.migrations`).
  - A migrated file is first backed up as `config.json.v<old>.bak`, then rewritten on the next save.
- **IPC:** `qs ipc call config get|set|status` (`set <path> <json value>`), for scripts and diagnostics.
- **Translations** (`TranslationService.qml`, logic in `translationLogic.js`):
  - Every user-visible text, including accessible names, is a key in `translations/es.json` and `translations/en.json` (flat key → text, `{name}` placeholders). QML shows it with `TranslationService.tr(key, params)` inside a binding. Both files must have the same keys and placeholders.
  - The setting `language` is `auto` (default), `es` or `en`. `auto` takes the first supported system language, and Spanish otherwise. Changes apply live.
  - A missing key falls back to Spanish and then to the key, and is logged once. A missing or invalid file makes the service `degraded`.
  - Dates and numbers use `TranslationService.locale`; `dateFormat` is its long date without the weekday. Log messages stay in English.
  - IPC: `qs ipc call translation status|tr|date`. `MAO_SHELL_DEV_TRANSLATIONS_DIR` replaces the directory in tests.
- **Limitation:** if `~/.config/mao-shell/` does not exist when the shell starts, a `config.json` created there by hand is not noticed until the next reload. Files written by the service, and edits to an existing file, are picked up.

---

## 6. Wallust Color Integration

Wallust is the default provider for wallpaper-derived color palettes.

mao-shell consumes and interprets its output; it does not replace Wallust.

### Responsibilities

The theme service must:

1. Detect the availability of Wallust.
2. Read its generated color palette.
3. Inspect and support the actual output format available on the system.
4. Map raw colors to mao-shell semantic theme roles.
5. Provide a fallback palette when Wallust is unavailable.
6. Propagate palette changes to dependent components.
7. Support smooth transitions between palettes where practical.

### Rules

- Never assume Wallust's output paths or format without inspecting the installed environment.
- Do not overwrite Wallust configuration or templates. The only exception is the single mao-shell JSON template entry described in AGENTS §7, added with a backup and authorization.
- The palette source is that mao-shell JSON template. Wallust's internal cache (`~/.cache/wallust/`) and other applications' generated templates are not read.
- **Template:**
  - The source is `config/wallust/mao-shell.json` in the repository. It is installed as `mao-shell.json` in Wallust's templates directory.
  - Its target is `~/.cache/mao-shell/wallust.json`: a JSON object with `background`, `foreground` and `color0`–`color15` as `"#RRGGBB"`, plus `"source": "wallust"`.
- Do not duplicate Wallust's palette-generation functionality.
- Do not make individual modules read Wallust files directly.
- Keep the theme service responsible for all palette interpretation.

Manual visual overrides must be handled by mao-shell's theme system without silently changing Wallust's configuration.

---

## 7. Shared Services and State Ownership

Services provide reusable functionality and shared application or system state.

Each shared state must have a clearly defined owner.

### Examples

```text
services/
├── theme/
├── config/
├── hyprland/
├── audio/
├── network/
├── bluetooth/
├── notifications/
├── media/
├── clipboard/
├── assistant/
├── weather/
├── updates/
├── tray/
├── system/
└── assistant/
```

### Rules

- A service must have one clear responsibility.
- Services must expose documented public interfaces.
- Modules consume service state rather than implementing duplicate integrations.
- Shared state must not have multiple competing owners.
- Services must notify consumers when relevant state changes.
- Service initialization and shutdown must be predictable.
- Optional integrations must report their availability.
- Service failures must be isolated whenever possible.

Do not create duplicate background processes or daemons when the operating system already provides the required functionality.

Prefer existing system services, D-Bus interfaces, and Quickshell capabilities.

### Service implementation convention

- A service is a Quickshell singleton: `pragma Singleton`, root type `Singleton`, file `services/<area>/<Name>Service.qml`. It is imported as `import qs.services.<area>`.
- Every service exposes read-only status properties:
  - `status`: one of `"initializing"`, `"ready"`, `"unavailable"` (an optional dependency is missing), `"degraded"` (working with reduced data) or `"failed"`.
  - `errorString`: empty unless the status is `"failed"` or `"degraded"`.
- Optional integrations also expose `available` (bool).
- Logic that needs unit tests lives in a `.js` file next to the service (§21.2).
- **Initialization order:** singletons are created on first use. A service that depends on another references it directly, so the dependency is created first. Services never depend on modules, and modules never assume a service is `"ready"`; they react to `status`.
- **Lifecycle:** a service owns its timers, processes and file watchers and stops them on destruction. Asynchronous results are checked against the current state before they are applied.

### Module loading

- **Registry:** `core/moduleRegistry.js` (`MODULES`) lists every feature module as `{ name, path, kind }`:
  - `name`: lowercase kebab-case;
  - `path`: relative to the shell directory, without `..`;
  - `kind`: `global` or `screen`.
  Only registered files are ever loaded.
- **Configuration:**
  - Every registered module is enabled by default. `modules.disabled` (a list of names) turns modules off and back on live.
  - Unknown names and non-string items are logged and ignored.
  - The configuration never supplies a file path.
- **Loading:**
  - Modules start only after `ConfigService` has left `initializing`, so a disabled module is never started at all.
  - Each module is loaded through `core/ModuleLoader.qml`, which compiles the file at runtime from a `file://` URL. Quickshell's `qs:` tree only contains files reached through imports from `shell.qml`, so a module's own sibling components would not resolve there. A module that fails to compile or instantiate is logged under `mao.core.modules`, its loader reports `status: "failed"`, and the rest of the shell keeps running.
  - `ModuleLoader.active` creates and destroys the instance. Its `status` is `loading`, `active`, `disabled` or `failed`.
- **Kinds:**
  - A `global` module has one instance, named after the module.
  - A `screen` module has one instance per monitor, created inside that monitor's `ScreenScope` and named `<name>@<screen>`. It receives the scope as the initial property `screenScope`, which it must declare (`required property var screenScope` or `property var screenScope`), and binds its windows' `screen` to `screenScope.screen`. Instances follow hotplug, and each one has its own loader, so a failure stays on its monitor.
- A module's root object is non-visual (`Scope`). Its surfaces are windows created inside it.
- **Development module:**
  - `MAO_SHELL_DEV_MODULE` (a relative `.qml` path) and `MAO_SHELL_DEV_MODULE_KIND` (`global` by default, or `screen`) add the extra module `dev`. `run-nested.sh --dev-module` and `--dev-module-kind` set them.
  - An invalid path or kind is logged and ignored.
- **IPC (diagnostics):** `qs ipc call modules list` returns `[{ name, kind, screen, status, error }]`.
- **Hot reload:** Quickshell only watches files it reaches through imports. `ModuleLoader` therefore watches the module's root file with a `FileView` and calls `Quickshell.reload(false)` when it changes, following `Quickshell.watchFiles`. Other files inside a module are not watched. After editing them, save the module's root file or `shell.qml` to reload.

---

## 8. Graceful Degradation and Capability Detection

mao-shell must adapt to the actual system environment.

Optional integrations and hardware capabilities must be detected individually.

Examples include:

- PipeWire and audio devices.
- NetworkManager or alternative network management infrastructure.
- BlueZ and Bluetooth adapters.
- GPU monitoring interfaces.
- Battery and power information.
- Wallpaper utilities.
- Hardware temperature and fan sensors.
- Installed screenshot tools.
- Available media players.

### Rules

- Never assume an optional service is installed.
- Never assume hardware capabilities exist.
- Detect capabilities before exposing dependent functionality.
- Hide unavailable information when it would otherwise be misleading.
- Show an explicit unavailable or unsupported state when appropriate.
- Preserve the functionality of unrelated modules.
- Do not install missing system dependencies automatically without user authorization.

A missing optional integration must not prevent mao-shell from starting.

---

## 9. Non-Blocking Process Execution

External processes may be required for system integrations that are not adequately covered by Quickshell APIs.

All process execution must be safe and non-blocking.

### Rules

- Prefer native Quickshell functionality and existing D-Bus interfaces when appropriate.
- Use argument-safe process invocation.
- Never interpolate user-controlled values into shell command strings.
- Validate arguments before execution.
- Avoid unnecessary shell wrappers.
- Never block the UI thread with synchronous operations.
- Handle process completion, errors, and exit codes explicitly.
- Implement timeouts where appropriate.
- Support cancellation for operations that may take a long time.
- Prevent duplicate executions when an operation is already running.
- Report failures clearly.
- Never report success before the operation has actually succeeded.

Process output must be handled according to its purpose and must not be allowed to freeze rendering or consume unbounded resources.

Commands that modify the system or perform sensitive operations must follow the project's authorization and safety rules.

### Command runner (`core/CommandRunner.qml`)

Services run external commands only through `CommandRunner` (`import qs.core`), or `CommandStream` for long-running ones (below). Each service owns its runners; modules never run commands. Pure logic is in `core/commandLogic.js`, unit tested in `tests/core/tst_commandLogic.qml`, and the runner itself in `tests/integration/command-runner.sh`.

- **Command:** an argument array `[program, args...]`, checked by `validateCommand` before every run. The program is a bare name looked up in `PATH`, or an absolute path. There are at most 64 arguments of at most 4096 characters each, and no NUL characters. Values never go through a shell string. `sh -c` is allowed only with a constant script that interpolates nothing. Two exist:
  - the runner's `command -v` lookup, which receives the program as a positional argument;
  - the hwmon discovery in `services/system/metricsLogic.js` (`HWMON_SCRIPT`), where the shell expands fixed sysfs globs. `find` cannot walk sysfs reliably because of symlink loops.
- **One run at a time:** `run()` returns `false` while a run, or its lookup, is in progress. A service that polls skips that tick.
- **Timeout:** `timeoutMs` (default 10 s). The runner sends SIGTERM, then SIGKILL after `killGraceMs` (default 2 s). `cancel()` stops a run the same way.
- **Result:** `finished(result)` carries `{ outcome, exitCode, stdout, stderr, truncated }`. The outcome is `ok` (exit status 0), `failed` (another status, or a crash), `timeout` or `cancelled`. Each stream is kept up to `maxOutputChars` (default 1 MiB). Success is never reported before the process has exited with status 0.
- **Missing program:** before its first run, the program is looked up once with `sh -c 'command -v -- "$1"' sh <program>`. If it is missing, `status` becomes `unavailable`: this is logged once at info level, and `run()` returns `false` without retrying. `recheck()` forgets the result, and so does a change of program. Quickshell's `Process` only logs a warning for a binary it cannot start and emits no signal, which is why the runner looks the program up first.
- **Status:** `idle`, `running`, `unavailable` or `error` (an invalid command, logged as a warning), plus `errorString` and `lastOutcome`.
- **Logging** (`mao.core.command`): a failure or timeout is a warning with a one-line stderr excerpt of at most 300 characters. It is logged only when the outcome changes, so a command that keeps failing does not flood the log. Full output is never logged.

### Command stream (`core/CommandStream.qml`)

With `lines`, each line of stdout is given at once. `input` is written to stdin, which is then closed: for private or long texts, which must not be arguments.

Long-running commands that report events line by line, such as `ip monitor`, go through `CommandStream` (`import qs.core`). The same rules apply as for `CommandRunner`: the command is validated by `validateCommand`, and the program is looked up once and becomes `unavailable` without retries until `recheck()`. It is tested in `tests/integration/command-stream.sh`.

- **Enabled:** the process runs while `enabled` is true, and stops when it becomes false.
- **Lines:** `line(text)` for each line, cut at `maxLineChars` (default 4096). `started()` is emitted on every start, so the service re-reads the state it may have missed.
- **Restart:** a process that exits while enabled is restarted after `nextDelay(restartDelayMs, quickExits - 1, maxRestartDelayMs)` (default 1 s, up to 5 minutes). A run that lasted `stableMs` (10 s) resets the delay. The exit is logged as a warning once per change of status; output is never logged.
- **Status:** `stopped`, `running`, `restarting`, `unavailable` or `error`.

### Polling

- Prefer events: Quickshell APIs, D-Bus signals and file watches. Poll only when no event source exists.
- Poll only while something consumes the value, such as a visible widget or an open panel or dashboard. Stop the timer otherwise.
- Intervals are configurable and clamped with `clampInterval`. The defaults are: CPU and memory from `/proc` 2 s (`metrics.intervalMs`, range 1–60 s); GPU (`nvidia-smi`) and temperatures 5 s (`metrics.slowIntervalMs`, range 2–60 s). Update checks are not polled at these rates; P3-010 defines their schedule.
- Files under `/proc` and `/sys` are read with `FileView.reload()`, not with a process.
- **Backoff:** after consecutive failures or timeouts, the next poll waits `nextDelay(interval, failures, maxMs)`. The delay doubles with each failure and is capped at `maxMs` (default 5 minutes). One success resets it to the base interval.
- `unavailable` stops polling. Only an explicit `recheck()` resumes it (for example from a settings action), so there is no retry loop.

---

## 10. Performance and Resource Management

mao-shell must remain responsive and lightweight.

The shell is a continuously running desktop component, so unnecessary CPU, memory, and GPU consumption must be avoided.

### Rules

- Avoid expensive work during component initialization.
- Avoid unnecessary QML bindings and repeated calculations.
- Avoid excessive timers and polling.
- Prefer event-driven updates when the underlying service supports them.
- Cache expensive results when appropriate.
- Update hardware metrics at reasonable intervals.
- Avoid unnecessary image decoding and thumbnail generation.
- Use asynchronous operations for potentially slow tasks.
- Release resources when modules or windows are no longer needed.
- Avoid unnecessary animations when components are hidden.
- Respect reduced-motion settings.
- Prevent duplicate service instances.

Performance-sensitive features must be evaluated on the actual target environment rather than assumed to be efficient.

---

## 11. Multi-Monitor and Wayland Compatibility

The shell must be designed for Wayland and multi-monitor environments.

Hyprland is the target compositor, but compositor-specific functionality must be isolated behind appropriate services.

### Rules

- Do not assume a single monitor.
- Respect per-monitor resolution, scale, and orientation.
- Support monitor connection and disconnection.
- Handle fractional scaling where supported.
- Associate shell surfaces and widgets with the correct monitor.
- Avoid hardcoded screen coordinates.
- Recalculate layouts when monitor geometry changes.
- Do not manipulate normal application windows unless explicitly required.
- Do not assume X11-specific behavior or APIs.

Quickshell owns shell surfaces; Hyprland manages normal application windows.

Compositor-specific functionality must not be spread throughout unrelated UI components.

### Implementation (`core/ScreenScopes.qml`, `core/ScreenScope.qml`)

- `shell.qml` creates one `ScreenScopes`. It keeps one `ScreenScope` per entry of `Quickshell.screens` through `Variants`, so a connected monitor gets a scope and a disconnected one has its scope destroyed.
- A `ScreenScope` exposes `screen` (the `ShellScreen`), `name`, `x`, `y`, `width`, `height`, `devicePixelRatio` and `orientation`, all live.
  - Geometry is in logical pixels in the global layout, so it already reflects the scale: a 1920x1080 output at scale 1.5 is 1280x720.
  - `devicePixelRatio` is Qt's integer output scale (1.5 → 2). Qt applies the exact fractional scale to each window. The exact compositor scale is Hyprland-specific and is not read in `core/`.
- Per-monitor surfaces bind their `screen` to the scope's `screen`. Modules attach to scopes as `screen` modules (§7).
- Each scope hosts the enabled `screen` modules (§7, module loading) and exposes their loaders as `moduleLoaders`.
- Logging category `mao.core.screens`: `info` when a monitor is added or removed, `debug` on geometry, scale and orientation changes.
- IPC (diagnostics): `qs ipc call screens count` and `qs ipc call screens list`.

### Perimeter bars (`modules/bar/`, `screen` module)

- `BarFrame` draws all four bars as one full-screen layer surface:
  - namespace `mao-shell-frame`, layer `top`;
  - `ExclusionMode.Ignore`, no keyboard focus;
  - one `Shape` with an odd-even fill: the screen rectangle minus the inner desktop area, whose corners are rounded with `radiusLg`.
  - Its input `mask` is the same shape, so the desktop area inside the frame passes pointer input to the windows below.
- Four `BarExclusion` surfaces (namespaces `mao-shell-bar-<edge>`) reserve the space: `exclusiveZone` equal to the bar thickness, transparent, with an empty input region.
  - The frame cannot reserve space itself, because it covers the whole screen.
- `BarEdge` gives each bar start, center and end sections: horizontal on top and bottom, vertical on left and right. They are exposed as `topEdge`, `bottomEdge`, `leftEdge` and `rightEdge`.
- **Widget feedback** (P5-003): `WidgetHost` gives every clickable widget (one with a `panel`, or declaring `clickable: true`) a fading hover backdrop and a small elastic shrink while pressed (a `PointHandler`, which also sees presses the widget's own `MouseArea` takes); a widget whose own buttons already react declares `hoverBackdrop: false`. A widget grows and fades in when it starts taking space (`present`), not when its whole bar is shown again. The mouse wheel goes through `wheelLogic.notches` (120 per notch, touchpad deltas added up) and only on widgets with a 0 to 100 value or a clear next and previous (volume, workspaces).
- **Hover bulge** (P5-002, `COMPONENT_SPECS.md` §5.4, settings `bars.hover.swell`, `lift`, `zoom` (0 to 100 %) and `width` (50 to 200 %), in Settings → Animations; `barLogic.bulge` turns them into px and scale): one swelling for the whole frame. Each `BarEdge` reports where the pointer is (`pointerOver`, `pointerAt`; a HoverHandler that takes no events). `BarFrame` turns the desktop hole's border into a closed path (`barLogic.perimeter`: four edges and four corner arcs), projects the pointer onto it (`nearestOnPerimeter`) and draws it as one polyline with a cosine-shaped swelling along the inward normal (`holePoints`), so it bends round the corners and slides from one bar to the next. One `presence` value (0 to 1) drives both the swelling and the lens, so the lens still works with no swelling; it and the centre follow with `SpringFollow`; the centre moves the short way round; a new swelling starts at the pointer. Nothing swells below the full motion level or in edit mode. The input region is unchanged, so the swelling never takes clicks.
  - **Bar lens:** while the swelling reaches a bar (`barLogic.lensWeight`: full on its own edge, fading away from it, so a swelling in a corner reaches both bars), the `BarEdge` is drawn through `assets/shaders/barlens.frag` (`layer.effect`): every pixel near the pointer is lifted toward the desktop and slightly magnified with the same cosine shape, so each icon and character moves on its own (at 100 %: 6 px and 30 % larger; it spreads 1.5 times wider than the swelling, so the change is gradual). The layer exists only while the lens is active. Input is not changed; the shift is small enough that clicks still land.
- Thickness comes from `barThicknessTop` and `barThickness`. The colour is `surface` with `surfaceOpacity`.
- **Visibility** (`bars.<edge>.visibility`, validated by `barLogic.js`; an invalid value falls back to `always` with a warning):
  - `always`: visible and reserving its space.
  - `autohide`: reserves no space and leaves a `barIndicatorThickness` line on screen. A `HoverHandler` on the shown strip reveals the bar. It retracts 700 ms after the pointer leaves.
  - `hidden`: not drawn, no reserved space, no input.
  - Transitions use `durationNormal` and `easing`, and are instant with reduced motion.
  - The frame and its input region follow the thickness each bar shows, and widgets slide with their bar.
  - An inner corner's radius scales with the less shown of its two bars, so it is square where a bar is missing.
- Blur needs a Hyprland layer rule for the `mao-shell-frame` namespace (`blur = true, ignore_alpha = 0`). `services/hyprland/LayerBlurService.qml` applies it, and those of `mao-shell-overlay`, `mao-shell-panel` and `mao-shell-scrim`, live with `hyprctl eval` at start and after `configreloaded`; a new blurred namespace is added to its `rules`. How strong the blur is comes from Hyprland's `decoration:blur`. Test: `layer-blur.sh`.
- A Hyprland option in Settings (P5-031) is a field of `settingsLogic.js` with `option: "<Hyprland's name>"` (`factor: 100` shows it as a percentage, `int: true` for a choice of numbers). `SettingField` reads and changes it through `HyprlandOptionService` only and adds the "Hyprland" button. Lua calls are sent with `monitorLogic.evalCommand`, which splits them so that no argument passes CommandRunner's 4096 characters. An option without a field is in the advanced list (`HyprlandAdvanced.qml`, `hyprlandCatalogLogic.js`), built from `hyprctl -j descriptions` (`HyprlandOptionService.readCatalog`, `catalog`) and the kind `getoption` gives; giving an option a field moves it out of that list by itself.
  - `run-nested.sh` adds it to the nested config.
  - Adding it to the user's configuration is part of the authorized production switch.
- Without Wayland (headless tests) there is no `PanelWindow` backend. The bar module fails there, and the failure is isolated.

### Bar widgets (`core/widgetRegistry.js`, `modules/bar/WidgetHost.qml`)

- **Registry:** `WIDGETS` in `core/widgetRegistry.js`, shared by the bar module and the settings (`services/config/barSettingsLogic.js`), since services never depend on modules. Each entry is `{ type, path, orientations, defaults, limits }`.
  - `orientations` is `horizontal` (top and bottom bars), `vertical` (left and right bars) or both.
  - `defaults` also define the allowed setting keys and their types.
  - `limits` (optional) give the settings window a number setting's `[min, max]` or a text setting's maximum length.
  - Widget files live in `modules/bar/widgets/`.
- **Distribution:** `bars.<edge>.widgets` in the configuration, a list of `{ type, id, section, enabled, settings }`.
  - `id` is unique across bars, and defaults to `<edge>-<index>`.
  - `section` is `start`, `center` or `end` (default `start`).
  - `enabled` defaults to `true`.
  - `normalize()` validates it. These entries are skipped with a warning: unknown types, a widget on a bar orientation it does not support, invalid or duplicate ids, invalid sections and invalid `enabled` values.
  - Unknown or mistyped settings fall back to the defaults with a warning.
  - Warnings are logged when the set of errors changes, not on every configuration change.
- **Changes:**
  - The whole list is changed through the config service, for example `qs ipc call config set bars.left.widgets ' [...]'`. That covers order, moving between bars, enabling and settings.
  - The settings window's Bars section (P4-028) edits it through `SettingsService.editWidget(edge, op, id, arg)` (IPC `settings editWidget`): `add`, `remove`, `move`, `shown`, `option` and `bar`. `barSettingsLogic.check` refuses a list with unknown types, a type on a bar it does not fit, invalid options or an id used on another bar. The editor writes out missing ids and saves each list in section order. Bars only places widgets (user decision 2026-12-07). Options a user changes are shared by every widget of a type: the registry entry's `shared` names a configuration group (`clock`, `workspaces`, `performance`, `audio`, `networkWidget`, `bluetooth`, `weatherWidget`, `screenshotWidget`, `keyboard`; `openApps` and `favorites` are read by their widgets), edited in a Settings section of its own (`settingsLogic.sectionForWidget`), and WidgetHost passes it in `settings` under the widget's own settings. A widget's own settings are only what edit mode changes (its width, registry `size`). Configuration version 2 moved the version 1 per-widget options to those groups (`widgetRegistry.liftOptions`; the first widget's value wins, saved layout profiles lose them), written with a `.v1.bak` backup at the next change.
  - Changes apply live on every monitor, since each bar instance reads the same configuration, and are persisted by the config service.
  - A section is rebuilt only when its own widget list changes.
- **Widget contract:**
  - The root is an `Item` that declares `settings` (object), `vertical` (bool) and `screenScope`.
  - Its size is its `width` and `height` (by default its implicit size). A widget with width or height 0 takes no space and no spacing.
  - Optionally it declares `property real room`: `WidgetHost` binds it to the length its section can give it. That is the section's free length minus the other visible widgets in the section. The center section gets what the longer of start and end leaves on both sides, so it stays centred; start and end share what the center leaves. A widget uses `room` to shrink or hide. Only one widget per section should depend on `room`, or the two would form a binding loop.
  - It uses theme tokens and services, never its own persistence.
- **Isolation:** `WidgetHost` compiles each widget from a `file://` URL. A widget that fails is logged under `mao.modules.bar`, takes no space, and the bar keeps working.
- **Development:** `MAO_SHELL_DEV_WIDGET` (a relative `.qml` path) registers the extra type `dev`. Test widgets live in `tests/widgets/`.
- **Layout profiles** (P4-021, `services/layout/LayoutService.qml`, `layoutLogic.js`; `modules/settings/LayoutEditor.qml`, field `layouts.profiles` of kind `layouts` at the top of Settings → Bars):
  - A profile is `{ name, bars }`: each bar's visibility and widget list (ids written out). They are kept in `layouts.profiles`, with `layouts.active` naming the one applied last. Names are trimmed, 1 to 40 characters, unique without case; at most 20 profiles.
  - A profile is checked in full before it is applied (visibility values, and each widget list with `barSettingsLogic.check` against the profile's own bars); an invalid one is listed and never applied. Applying writes the four bars and the active name with one `ConfigService.setAll`, so no mixed state is ever shown.
  - `unsaved`: the bars show a layout kept in no profile and different from the default. Applying a profile or the default then asks first (`PanelService.confirm`); deleting always asks. The settings catalogue refuses `layouts.profiles` (read only): it changes only through `LayoutService`. IPC `layouts`.
- **Desktop Edit Mode** (P4-020, `services/layout/EditModeService.qml`; `modules/bar/EditLayer.qml`, `EditPanel.qml`, `editLogic.js`):
  - The service holds whether edit mode is on, the monitor it started on (`screen`), the selected widget, the last removal (undo, 8 s) and the last refusal (`message`). Every edit goes through `SettingsService.editWidget`, so it is checked and saved like the Bars section; two more steps exist for it: `place` (drag-and-drop: a bar, a section and the widget it goes before) and `insert` (undo of a removal; refused when the id is used again). IPC `editmode`.
  - `BarFrame` while editing: every bar is shown at full size (`shownModes`; `BarExclusion` keeps the configured reservation), the frame takes all input of its monitor, the desktop area is dimmed and notification cards are hidden. Only the monitor in `screen` shows `EditPanel` and takes the keyboard.
  - `WidgetHost` opens no panels while editing and draws an outline (filled when selected). `EditLayer` is one pointer layer over the frame: a press selects the widget under it, a drag past 8 px shows the target bar's three sections and a marker, and the drop calls `place`. The section is the third of the bar under the pointer; the position comes from the widgets' centres (`editLogic.dropPoint`). A bar the widget does not fit is shown in the error colour and the drop is refused.
  - Resizing changes the registry's `size` setting (window title and media: `maxWidth`) in steps of 20 px within its limits; other widgets keep their own size.
  - Drag-and-drop works within one monitor; the distribution is the same on every monitor anyway.
- **Panels** (`services/panels/PanelService.qml`, `modules/bar/PanelHost.qml`):
  - **State:** one panel is open at a time, named after the widget id that owns it.
    - `PanelService` holds `{ name, screen, mode }`; the logic is in `panelLogic.js`.
    - `hover` panels are contextual: opening one never changes state, but its controls work. `pinned` panels come from a click or IPC.
    - A hover panel never replaces a pinned one.
    - IPC: `qs ipc call panels open|close|toggle|status`.
  - **Opening:**
    - A widget offers a panel by declaring `property Component panel` (and optionally `panelOnHover: false`).
    - A widget whose parts take different clicks (the tray) sets `panelOnClick: false` and opens its panel itself with `PanelService.open`; a declared `property string widgetId` receives the id the panel is named after.
    - `WidgetHost` opens it on hover and toggles it pinned on click. A control inside the widget takes its own clicks (`MouseArea`), so they do not pin.
    - A widget that starts empty must not depend only on its children's `visible`: below a hidden host they get no visibility change, so also set their size to 0.
  - **Drawing:**
    - `PanelHost` draws the panel inside the bar frame as a tab that grows inward from its bar, centred on the widget and kept inside the desktop area.
    - The frame draws its background as a separate `ShapePath` and adds it to the input region. A single odd-even path with the extra rectangle mis-triangulated.
    - Growing and shrinking use `durationNormal`, instant with reduced motion.
    - An auto-hide bar stays revealed while its panel is open.
  - **Closing:**
    - Hover panels close 300 ms after the pointer leaves both the trigger and the panel. While a button pressed inside is held, the panel stays and the frame takes input everywhere, because the compositor ends a drag that leaves the input region.
    - While a pinned panel is open, the frame takes `WlrKeyboardFocus.Exclusive`; Escape closes the panel.
    - A `HyprlandFocusGrab` closes it on a click outside. The grab starts 50 ms after the panel opens, because it was cleared at once when it started together with the keyboard focus change.
  - The `BarEdgeState` strips are disabled unless their bar is `autohide`, so they do not take hover from the widgets.
  - **Keyboard:**
    - Inside a pinned panel, Tab moves through its focusable items in order (wrapping) and the `FocusRing` shows where focus is.
    - On close, Hyprland returns keyboard focus to the window that had it.
- **Module bar panels:** a module registers a panel with `PanelService.registerPanel(name, component)`. The bars draw it like a widget's panel, out of the widget that declares `readonly property string panelName: <name>` (`WidgetHost.panelName`, matched by `BarEdge.findHost`), or else out of the middle of the right bar (`BarFrame.findHost`). Content that declares `property string edge` gets the panel's bar, and one that declares `readonly property var parts` (two or more rects in its coordinates) gets a stepped shape (so panel content must not use the name `parts` for anything else; the wellbeing panel did, and its input region broke): the frame draws the parts as one outline with rounded steps (`barLogic.tabPieces`) and takes input only over them. Content that animates its own size declares `readonly property bool animatesSize: true`, and PanelHost then follows it without its own size animation. It draws the confirmations asked while it is open and stays open (`PanelService.dialogInPanel`); a widget's panel is closed first and `modules/dialogs` shows the confirmation.
- **Surfaces** (`components/panels/`, state in `PanelService`):
  - **Types:**
    - `OverlayHost` (`name`, content) is a full-screen overlay with a dimmed background.
    - `LateralPanel` (`name`, `views`, `subpanels`) has a fixed sidebar. Its size depends only on the monitor (`lateralLogic.js`): main panel 720×640 at most, subpanels 412 wide, so the bar dashboards (380 px of content) fit as subpanels. No module uses it since the General Dashboard became a bar panel (P5-024); it stays for the visual preview and later floating panels.
    - Both register their name with `PanelService` and open on the focused monitor.
  - **Window:** `SurfaceLoader` creates `SurfaceWindow` only while the surface is open, plus its closing animation. It loads it by URL, so modules also load headless. When the monitor is removed, `PanelService` closes the panel and the window goes at once.
  - **State:** `view` and `subpanels` (oldest first) live in `PanelService`. A third subpanel closes the oldest; a view change closes them all. Visited views stay loaded while the panel is open, and the last view is remembered.
  - **Closing:** `back()` (Escape, back arrow) closes the dialog, then the newest subpanel, then the panel. In a lateral panel, Escape closes the subpanel under the pointer first, and a click on an empty part of the main panel closes the subpanels. A click outside, or on another monitor (`HyprlandFocusGrab`), closes the surface. Escape auto-repeat is ignored. Content must accept clicks on what it draws.
  - **Focus:** each level is a `FocusScope`, so closing a level returns the focus to the item that had it below. The root of the content gets the focus and chooses its first item with `focus: true`.
  - **Confirmation:** `PanelService.confirm(request)` returns an id, and `answered(id, accepted)` follows exactly once. Requests are destructive unless they say `destructive: false`, and then the focus starts on Cancel. Tab stays inside. It is drawn by the open surface or module bar panel, or by `modules/dialogs` when none is open. Changing the panel or losing the monitor cancels it. IPC can cancel it but never accept it.
  - **Namespaces:** `mao-shell-panel` (blurred) and `mao-shell-overlay`, on the overlay layer.
- **Launcher** (`modules/launcher/`, `services/applications/ApplicationService.qml`):
  - `apps` is a plain snapshot of `DesktopEntries`, sorted by local usage, then last use, then name. `search(query)` needs every word to match and ranks name prefix, word prefix, name, keywords and description.
  - `launch(id)` passes the parsed argument array to `Quickshell.execDetached`. It returns "" or a translation key. "" means started: a detached process reports no result.
  - Terminal applications get the setting `applications.terminal`, or the first of `$TERMINAL` and the known terminals that exists. Each terminal's way of taking a command is in `applicationLogic.js`. Mao-Term is the first of the known ones, also at `~/.local/bin` (the session's PATH may not have it), and only when it accepts `-e`: `LOOKUP_SCRIPT` searches its binary for `desktop.toml`, which came in the same version (running an older one with an unknown option opens a window).
  - **Login screen** (`themes/sddm/mao-shell/`, `services/session/LoginThemeService.qml`, logic in `loginThemeLogic.js`, `scripts/login-theme.sh`, `COMPONENT_SPECS.md` §30.4, P5-036): a Qt 6 SDDM theme that imports nothing of the shell (SDDM runs it as its own user, who cannot read the home). Only `Main.qml` uses SDDM's context objects; `icons` links to `assets/icons` and the installer copies the files. The theme is root's; `theme.conf.user` links to `/var/lib/mao-shell-login` (`MAO_SHELL_LOGIN_DIR`), which is the user's, and `greeterLogic.js` checks every value read from it. The service writes there, three seconds after the last change, the applied palette and copies of the background and video (`ffmpeg -c copy` without sound, or `cp`), each only when its path, size or date changes. IPC `loginTheme status|refresh`. Tests: `tests/themes/tst_sddmTheme.qml` (stand-ins for SDDM's objects), `tests/integration/login-theme.sh` and `engine-service.sh`. To see it without a window: that test's harness with `QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=rhi QSG_RHI_BACKEND=opengl` and `grabImage`; `sddm-greeter-qt6` logs errors only with `QT_FORCE_STDERR_LOGGING=1`.
  - **Boot menu** (`scripts/boot-theme.sh`, `themes/refind/icons/`, `services/session/BootThemeService.qml`, logic in `bootThemeLogic.js`, `modules/settings/BootThemeEditor.qml`, `COMPONENT_SPECS.md` §30.5, P5-037): the script does everything, from a "look" of `key=value` lines that the service writes (`--look`, or asked with IPC `bootTheme look`) and it checks. It makes the images with ImageMagick at the size rEFInd draws them, puts rEFInd's own system icons on the same plate, and copies them before `refind.conf` changes; every replaced line stays behind a marker, and `revert` must give back the file byte for byte before `apply` writes. The service only reads the state, makes the preview (`$XDG_CACHE_HOME/mao-shell/boot-preview.png`) and opens the terminal. `MAO_SHELL_REFIND_DIR` replaces rEFInd's folder, without sudo. Raise `DESIGN` in the logic when the images change, so that Settings shows it as out of date. IPC `bootTheme status|look|refresh|preview|apply|revert`. Tests: `tst_bootThemeLogic.qml`, `tests/integration/boot-theme.sh`.
  - **Mao-Term's look** (`TerminalThemeService.qml`, logic in `terminalThemeLogic.js`, `COMPONENT_SPECS.md` §8.9, P5-035): writes `desktop.toml` in Mao-Term's folder (`$MAO_CONFIG_DIR`, else `~/.config/mao-term`) from `ThemeService.appliedPalette` (never a preview) and `terminal.follow`, `font`, `fontSize`, `opacity` (-1 and "" leave Mao-Term's own). Mao-Term watches that file and puts it over its `config.toml`. Only a file whose first line is `MARKER` is replaced or removed. `colours()` takes each of the six hues from the palette when it has it within 20°, else `themeLogic.TERMINAL_HUES` tinted with the accent, then `ensureContrast`. IPC `terminal status|refresh`. The nested session and the tests set `MAO_CONFIG_DIR`. Tests: `tst_terminalThemeLogic.qml`, `tests/integration/terminal-theme.sh`. Settings number fields with `ownText`, `ownBase` and `low` show that name instead of "Hyprland".
  - Usage is in `$XDG_STATE_HOME/mao-shell/usage.json` (state, not configuration), at most 500 entries.
  - `settingsApps`: the installed applications whose desktop entry has the category `Settings`, by name. The Control Center opens them (`COMPONENT_SPECS.md` §21.8); the list is whatever is installed.
  - `LauncherView` keeps the focus in the search field and forwards the list keys.
  - **Modes** by prefix, with a space so typing an application never switches mode: `c ` is the calculator (`calculatorLogic.js`, its own recursive-descent parser, never `eval`; arithmetic, parentheses, powers, `%` and `a ± b%`; length and nesting limits). Enter keeps the result in the field and in a five-line history of that opening; nothing is copied. `f ` searches files through `FileService`.
  - **Actions** (`services/applications/ActionService.qml`, logic in `actionLogic.js`, P5-019): `runBuiltin(id)` runs one mao-shell action through its service (the launcher's quick actions run through it too); `run(keyword)` runs a custom action from `launcher.actions` after `PanelService.confirm` when it asks first. `actionLogic.normalize` keeps only valid actions and steps (logged once per configuration change); the settings field kind `actions` checks a whole list with `actionLogic.check`, which refuses instead of dropping and allows actions without steps. Steps: `app` (ApplicationService.launch; skipped while `applicationLogic.isOpen` finds a window of it in WindowService, matched by `ApplicationService.entryId(appId)`, the desktop entry `DesktopEntries.heuristicLookup` gives, or by `applicationLogic.appKey`), `action` (fixed ids in `actionLogic.ACTIONS`, plus `sink:`/`source:` node names and `bt-connect:`/`bt-disconnect:` addresses), `command` (argument list checked by `commandLogic.validateCommand`, `Quickshell.execDetached`, no shell), `open` (absolute, `~/` or http(s) target, `xdg-open`). Global shortcuts: ActionService sets `HyprlandService.actionShortcuts`, which registers `action-<keyword>` and emits `actionShortcut(keyword)` (no import cycle). IPC `actions list|run`. Editor: `modules/settings/ActionEditor.qml`. Tests: `tst_actionLogic.qml`, `tests/integration/action-service.sh` with `tests/modules/ActionProbe.qml` (accepts a confirmation only with `MAO_SHELL_TEST_ACTIONS=1`).
  - **Activity profiles** (`services/activity/ActivityService.qml`, logic in `activityLogic.js`, `COMPONENT_SPECS.md` §28.3-28.4, P5-018): config `activity.profiles`, `activity.rules`, `activity.active` and `activity.before` (the parts before the first profile: `saved`, `visual`, `layout`, `palette`, `dnd`). `activityLogic.profilesOf` keeps only valid profiles (logged); the settings field kinds `activities` and `activityRules` check whole lists (`checkProfiles`, `checkRules`), which refuse instead of dropping. `switchTo(name)` applies only the parts that differ from now, each through its service (`SettingsService.apply("appearance.profile")`, `LayoutService.requestApply`, `PaletteService.choose`, `DoNotDisturbService`, `ActionService.run`); `""` restores `activity.before`. Rules: `activityLogic.step(state, rules, openApps, active)` is pure and decides the switch from `WindowService.windows`' app ids (`matches`: case and `.desktop` ignored, last dotted part compared); a manual switch quiets the rule in charge (`activityLogic.manual`). ActionService emits `activityRequested(name)` for the step `activity:<name>` and ActivityService listens (ActivityService imports ActionService, never the other way round). IPC `activity list|status|switchTo`; `testApps <json>` stands in for the open windows only with `MAO_SHELL_TEST_ACTIVITY=1`. UI: `modules/settings/ActivityEditor.qml`, `ActivityRuleEditor.qml`, `ChoiceChips.qml`; the dashboard tile `modules/dashboard/ActivityTile.qml` (choices from `dashboardLogic.activityChoices`, which keeps the active profile in view). Tests: `tst_activityLogic.qml`, `tests/integration/activity-service.sh`.
  - **Window look** (`services/hyprland/WindowLookService.qml`, logic in `windowLookLogic.js`, `COMPONENT_SPECS.md` §8.4, P5-030): config `windows.gapsIn`, `gapsOut`, `borderSize`, `rounding` (-1 is Hyprland's own) and `windows.paletteBorders`. Same way of applying as the keyboard layouts: before the first change `SAVE_ORIGINAL_SCRIPT` keeps one `hyprctl -j getoption` JSON per option in `$XDG_RUNTIME_DIR/mao-shell/windows-<instance>.json` (0600); `desired()` puts the settings (and, with paletteBorders, `ThemeService.appliedPalette`'s color3/color0, never a preview) over those values and `applyCommand()` writes one `hyprctl eval 'hl.config({ ... })'`: gaps as an integer or `{ top, right, bottom, left }`, colours as `{ colors = { "0xAARRGGBB" }, angle = N }` (Hyprland 0.57 refuses its own `getoption` gradient strings). Only values this file builds reach the Lua (integers and checked hex). With nothing set the kept values are applied and the file removed; `configreloaded` forgets the file and applies again. `own` gives Settings Hyprland's values (the kept ones, else the live ones). Settings number fields with `own: true` (min -1) show it in an empty field with a "Hyprland" button (`SettingField`). IPC `windowLook status|refresh` (not `windows`, which is WindowService's); `MAO_SHELL_WINDOWS_STATE` for tests. Tests: `tst_windowLookLogic.qml`, `tests/integration/window-look.sh` (fake hyprctl).
  - **Window rules** (`services/hyprland/WindowRuleService.qml`, logic in `windowRuleLogic.js`, `COMPONENT_SPECS.md` §8.5, P5-016): config `windowRules.rules`, an ordered list of `{ name, enabled, match: { class, title }, props }`; `PROPS` in windowRuleLogic is the catalogue of properties (kind, range), and a new property goes there first. Settings refuses an invalid list (`check`); the service leaves invalid rules out and logs how many (`rulesFrom`). Hyprland keeps the properties a redefined rule is not given, so every change applies all rules under new names `mao-<generation>-<name>` and turns the previous names off, in one `hyprctl eval '(function() ... end)()'`: general rules (a class that matches every window, no title) first, then the others. Only checked values, quoted with `luaString`, reach the Lua. The names in use are kept in `$XDG_RUNTIME_DIR/mao-shell/window-rules-<instance>.json` (0600; `MAO_SHELL_WINDOW_RULES_STATE` in tests), so a restarted shell turns off what the last one applied; `configreloaded` drops every live rule, and they are applied again. Import: `chooseFile()` (zenity) or `readUserRules()` runs `lua luaConfigReader.lua <file>`, a sandbox whose `hl.window_rule` only records (`require` only under the file's directory, no commands, no other files, a step limit); `parseUserRules` says what can be imported and why not, and `importRules(names)` replaces rules of the same name. `MAO_SHELL_HYPR_RULES_CONFIG` is the file read at first (the nested session passes the user's). `readOpenEffects()` reads the opacity and blur of one window per open application (`getprop`), only when asked. Editor: `modules/settings/WindowRuleEditor.qml` (field kind `windowRules`). IPC `windowRules status|refresh|chooseFile|importFile|readUser|userRules|importRules|readOpen|openEffects`. Tests: `tst_windowRuleLogic.qml`, `tests/integration/window-rules.sh` (fake hyprctl and zenity).
  - **Import from Hyprland** (`services/hyprland/HyprlandImportService.qml`, logic in `hyprlandImportLogic.js`, P5-031): `LuaConfigReader` (file dialog and `luaConfigReader.lua`, mode `rules` or `settings`; the only way a user's Lua file is read) gives the recorded `hl.config`, `hl.curve`, `hl.animation`, `hl.monitor`, `hl.gesture` and `hl.device` calls; the option names come from `hyprctl -j descriptions` (in Lua `-` is `_`) and their kinds and current values from `getoption`. Entries are `new`, `kept` or `no` with a `reason` (text `settings.hyprlandImport.reason.<reason>`). It only writes the configuration of the owner of each setting (`hyprland.*`, `windows.*`) with one `setAll`; displays go through `MonitorService.tryChange`.
  - **Usage statistics** (`services/usage/UsageService.qml`, logic in `usageLogic.js`, `COMPONENT_SPECS.md` §33.1, P5-020): `record(kind, id)` for `app`, `action` and `panel`, called by ApplicationService, ActionService and PanelService (not for `hover`); UsageService imports none of them, and its `cleared()` makes ApplicationService forget the launcher's `usage.json`. Data in `$XDG_STATE_HOME/mao-shell/statistics.json`, version 1: a bucket per day for the last 30 days, running totals and the session (keyed by logind's session `Timestamp`, read once with `busctl`; the shell's own start without logind). Screen time follows `ToplevelManager.activeToplevel` and an `IdleMonitor` of 5 minutes; stretches are capped (`MAX_STRETCH`) so a suspend is not counted, and while `resting` (bound by LockService) the time goes to `rest.lock`. Writes are batched (seconds after a count, minutes for time alone, and on exit). Periods `session`, `today`, `7`, `30`, `all`; `top`, `sum`, `durationText`, `compactText` (at most two digits, `usageLogic.compactDuration`). IPC `usage status|top|clear|flush`; `testFocus` and `testRest` only with `MAO_SHELL_TEST_USAGE=1`. UI: Settings → Statistics (`modules/settings/UsageStatistics.qml`, field kind `statistics`); the wellbeing widget, panel and tile (`modules/bar/widgets/Wellbeing.qml`, `WellbeingCard.qml`, `WellbeingChart.qml`, `WellbeingLegend.qml`, `modules/dashboard/WellbeingTile.qml`) split the session with `usageLogic.sessionShares` and colour it with `partColor` ({ role, strength } over the surface); the ring is the shared `components/indicators/Donut.qml` (`segments`, `highlighted`, `hoveredIndex`), and its owner lights the same part in the ring and the legend. Tests: `tst_usageLogic.qml`, `tests/integration/usage-service.sh`.
  - **Quick actions** (`launcherActions.js`, §19.6, §19.8): built from the services' state (session actions that logind allows, Do Not Disturb while mao-shell serves notifications, Bluetooth and its paired devices, Wi-Fi only with Wi-Fi hardware, audio devices that are not the current ones, the activity profiles that are not on and "none" while one is (P5-018), the dashboard, Control Center, power menu and settings), searched by translated name and keywords (`launcher.action.<key>.keywords`) and shown after the first three applications. The view runs each one through ActionService after closing the launcher; log out, reboot and shutdown get SessionService's confirmation. No web results.
  - **Command mode** (`!`, `services/applications/CommandModeService.qml`, `commandModeLogic.js`, §19.5): the allow-list agreed with the user on 2026-12-05 (system and network information: `uptime`, `date`, `cal`, `df`, `free`, `lsblk`, `uname`, `whoami`, `sensors`, `nvidia-smi`, `fastfetch`, `ip` read only, `ping` with at most 5 packets). Each command lists the options it accepts, with patterns for values and positional arguments; anything else is refused with the word at fault. The line is split into words (quotes keep spaces, nothing is expanded) and run through `CommandRunner` as an argument list, one at a time, with no input, stopped after 15 s, output cut at 64 KiB and escape sequences removed. Up/Down browse this shell session's commands; Esc or Ctrl+C stop the running one; `clear` and `help` are built in. Nothing is saved. IPC `commands`: `run`, `cancel`, `entries`.
  - IPC `launcher open <text>` opens it with text already typed (the module's own `IpcHandler`: the text is launcher UI state, not a service's).
- **Clipboard** (`services/clipboard/ClipboardService.qml`, logic in `clipboardLogic.js`, `COMPONENT_SPECS.md` §26), on the installed cliphist:
  - Recording (decided 2026-12-05): mao-shell runs two watchers (`wl-paste --type text|image --watch <store script>`, `CommandStream`) while `clipboard.recording` is on, with `clipboard.maxItems` (10–5000) as cliphist's `-max-items`. cliphist skips copies marked sensitive by password managers (`CLIPBOARD_STATE=sensitive`, wl-clipboard ≥ 2.3). The store script skips the first call of each watcher (what was copied before it started, for example during a pause), using a mark per `wl-paste` process in the runtime directory.
  - No duplicates: when another cliphist watcher serves the same Wayland display (found with `pgrep` and `/proc/<pid>/environ`, excluding the shell's own children), mao-shell starts none and `recorder` is `external`; that is the user's session until the production switch removes the two autostart lines (with authorization). No watcher without a Wayland display.
  - `refresh()` reads `cliphist list` when a view opens; nothing is polled. `preview(id)` decodes one item (text in memory, images to a 0600 file under `$XDG_RUNTIME_DIR/mao-shell/clipboard`, removed when the launcher closes). `copy`, `remove` and the wipe after `PanelService.confirm` run fixed `sh -c` scripts with the database and a checked numeric id as arguments: contents only travel through pipes and are never logged.
  - `MAO_SHELL_CLIPHIST_DB` and `MAO_SHELL_CLIPBOARD_PREVIEW_DIR` point tests and `run-nested.sh` at temporary files, so the user's history is never read or changed. IPC `clipboard`: `refresh`, `items`, `preview`, `previewState`, `copy`, `remove`, `clear`, `status`.
  - The launcher's `v ` mode lists and searches it with a preview of the selected item (Enter copies, Shift+Delete removes); quick actions open it, pause or resume recording and clear it. Settings section `clipboard`.
- **Wallpapers** (`services/wallpaper/WallpaperService.qml`, logic in `wallpaperLogic.js`; `modules/wallpaper/`; `COMPONENT_SPECS.md` §20):
  - Scan: `find -L` below `wallpaper.directory` (`~` expanded; jpg, jpeg, png, gif, webp, bmp, tif, tiff), at most 20,000, run when the selector opens and never polled. One entry per file (device and inode): the file itself rather than a link to it. Natural order by path. Measured 2026-12-05 on 1,891 images: 0.34 s.
  - Thumbnails: `vipsthumbnail` (else ImageMagick) at 400 px, JPEG, in `$XDG_CACHE_HOME/mao-shell/wallpapers/<device>-<inode>-<size>-<mtime>.jpg` (0600), so a changed image gets a new one. Two workers at `nice 10`, 12 images per run; each image is read through a link with a fixed name, so its name is never an option of the tool. A failure leaves `<key>.bad`: the image is left out and not tried again until it changes. After a complete, non-empty scan, files of keys no image has any more are deleted, at most 2,000 per scan and 64 names per argument (never after an empty scan, so an unmounted folder keeps the cache). Measured: 1,891 thumbnails in about 95 s in the background, 33 MB. Without a thumbnailer the grid shows the images scaled.
  - Apply (decided 2026-12-02): `awww img` without `-o` (every monitor) with the user's own transition (none with reduced motion), starting `awww-daemon` first when `awww query` fails. Then the palette: with `wallpaper.paletteScript`, the path is written to `wallpaper.pathFile` (when set; atomically) and the script runs without arguments, which reuses the user's Wallust script unchanged; without one, `wallust run -s <path>`. ThemeService follows the palette file. rEFInd and SDDM are not touched. Paths only travel as arguments.
  - Palettes (§20.5, 2026-12-06): one `nice 19` worker, 4 images per run, at most 400 images (`palettesStatus` `off` above, `unavailable` without Wallust). Each run writes its own Wallust configuration directory (the user's `wallust.toml` up to its first table, plus only the mao-shell template with a fixed target) and runs `wallust -d <dir> run -s -q --no-hooks` through a fixed-name link, with a temporary `XDG_CACHE_HOME` deleted after each image: Wallust's cache keeps 20 to 120 MB per image (user decision, 2026-12-06: keep only the result). Kept beside the thumbnails (0600): `<key>.json` (mao-shell's palette) and `<key>.wallust` (Wallust's final palette file, about 450 bytes), or `<key>.pbad`. A `.pbad` found by the first scan of a shell run is tried once more (a failure can be passing, such as a full disk); new failures wait for the next run. Without a palette script, applying runs `wallust cs -f wallust -s -q <key>.wallust` (measured 12 ms, no cache), else `wallust run -s <path>`. The scan reads the `.json` files back. Colour families (`wallpaperLogic.tonesOf`): a family with at least 3 of the 12 accents (color1-6, 9-14), else the most common. Swatches are each family's most vivid accent among the palettes. On apply, the precomputed palette goes to `ThemeService.adoptPalette` when awww is done.
  - Variants (P5-014, §8.3): after the palettes, five more Wallust palette modes of every image (`wallpaperLogic.VARIANTS`: complementary `darkcomp16`, intense `harddark16`, soft `softdark16`, sober `saliencedarkbalanced16`, light `light16`; Normal is the image's palette), one image per run at `nice 19`, the current wallpaper's first (`prioritize`), kept in `<cache>/variants/<key>.<variant>.json` and `.wallust` and pruned with the image. `palette.style` ("" = Normal) is applied on every wallpaper change: the theme takes the kept variant while awww works (read beside it), then `wallust cs -f wallust` on the kept file (`wallust run -p <mode>` while not made); after a palette script the variant goes on top and is pinned on screen meanwhile (`ThemeService.pinPalette`). `PaletteService` (`choose`, `preview`/`cancelPreview` through `ThemeService.previewPalette`) reads the current wallpaper's variants; a style chosen while a wallpaper is being applied is applied when it ends. The cards are `modules/bar/widgets/PaletteCards.qml`, shared by Settings, the `palettes` bar widget's panel and the `palettes` dashboard tile. `MAO_SHELL_WALLUST_DIR` (set by `run-nested.sh`) makes every apply use a Wallust configuration of its own, so development never writes the user's templates.
  - `MAO_SHELL_WALLPAPER_SCRIPT` and `MAO_SHELL_WALLPAPER_PATH_FILE` override the settings in tests and `run-nested.sh` (a fake script that records the path); `MAO_SHELL_AWWW_CACHE` gives awww a temporary cache; `MAO_SHELL_WALLPAPER_CACHE` and `MAO_SHELL_WALLUST_CONFIG` give thumbnails and palettes, and the Wallust settings, private places. IPC `wallpaper`: `refresh`, `status`, `images <query>`, `tone <family>`, `palette <path>`, `apply <path>`.
  - The selector is the overlay surface `wallpapers` (global shortcut `mao-shell:wallpapers`, launcher action, `panels toggle wallpapers`). It closes once awww shows the chosen image (the palette follows in the background) and stays open with the error when applying fails; hovering only changes the full-size preview behind the carousel (it waits 120 ms for the pointer to settle, then cross-fades). The carousel is endless: the cards are repeated (enough copies to fill both sides) and each move first jumps, without animations, to the copy from which it ends in the middle one; a rebuilt list goes back to the wanted entry there. The cards are parallelograms: a `Matrix4x4` shear with `clip`, and the opposite shear inside, so the image stays upright. The first card is always "random" (`WallpaperService.randomImage(query, tone)`, `wallpaperLogic.pickRandom`: any shown image but the current one), and it shows its pick, made when the selector opens and again only when the search or filter leaves it out; IPC `wallpaper random <query>`. Settings section `wallpaper`.
- **Animated wallpapers** (`services/wallpaper/EngineService.qml`, `EngineSlot.qml`, logic in `engineLogic.js`; `COMPONENT_SPECS.md` §20.6):
  - `linux-wallpaperengine` is a long-running child on the background layer, one process for every monitor. awww draws on the same layer, where the last surface to come is on top, so a run waits for `awww query` first. It is started through `setpriv --pdeathsig KILL`, so it ends with mao-shell even while frozen; it is frozen with SIGSTOP while locked, and does the full-screen pause itself.
  - Two slots: the next background replaces the one on screen only once its first capture exists (`--screenshot`), which is also how "on screen" is known. One that fails leaves the previous one; one that stops by itself is started again up to 3 times.
  - The capture is kept as `<thumbDir>/stills/<id>.jpg` and applied by `WallpaperService.applyStill` like any wallpaper, underneath the background: palette, variants, dashboard and lock screen need nothing of their own. Wallust reads the reduced copy in `stills/small/` (`source`).
  - Never any sound: always `--silent`, and videos get no sound server at all (`PULSE_SERVER` and `PIPEWIRE_REMOTE` pointing nowhere), so they do not appear in the volume mixer either.
  - The library comes from Steam's `libraryfolders.vdf` (`SCAN_SCRIPT`; package, Flatpak and Snap homes) unless `wallpaper.engine.directory` is set. `engineLogic.BROKEN` lists the workshop ids the program draws wrong: draw them again when it is updated and take out those that work.
  - `<thumbDir>/engine-assets` is a copy of Wallpaper Engine's effects in hard links with `common_softblending.h` corrected (`ASSETS_SCRIPT`, `--assets-dir`), made again when Steam changes them: a workaround for linux-wallpaperengine issue 761, to remove once pull request 763 is in the installed version. Never write through those links.
  - IPC `animated status|items|apply|stop|refresh`; `MAO_SHELL_ENGINE_SCREEN` names the monitor in tests without a compositor (`tests/integration/engine-service.sh`, with a fake program).
- **Keyboard layouts** (`services/hyprland/KeyboardLayoutService.qml`, logic in `keyboardLogic.js`, P5-029): `keyboard.layouts` ([{ layout, variant }], first four valid ones, checked against `/usr/share/X11/xkb/rules/evdev.lst`, read once) applied with `hyprctl eval 'hl.config({ input = { kb_layout, kb_variant } })'` (Hyprland 0.57 with a Lua configuration answers "unknown request" to `keyword`; `--batch keyword` is the fallback). Only checked codes reach the Lua string. Before the first change Hyprland's own values (`getoption -j`) are kept in `$XDG_RUNTIME_DIR/mao-shell/keyboard-<instance>.json` (0600; `MAO_SHELL_KEYBOARD_STATE` in tests) and restored for an empty list; after applying, `switchxkblayout all <n>` keeps the active layout. shell.qml loads the service at start. Drawings: `modules/settings/keyboardDrawings.js` (key labels, ISO/ANSI, 15 key widths per row) and `KeyboardDrawing.qml`; the widget's panel is `KeyboardCard.qml` (`select(n)`).
- **Screenshots** (`services/screenshot/ScreenshotService.qml`, logic in `screenshotLogic.js`, `COMPONENT_SPECS.md` §24, 2026-12-06):
  - The installed flameshot does the capture: `flameshot gui` (region, with its own tools) or `flameshot full`, with `-p <folder> -d <ms>` and `-c` when `screenshot.copy`. Run through `CommandRunner` as `sh -c <fixed script> sh <folder> <args>`, which creates the folder first; the folder is only an argument. flameshot's configuration is never read or written. Timeout 10 min (the selection waits for the user).
  - Folder: `screenshot.directory` (`~` expanded), else `$(xdg-user-dir PICTURES)/Screenshots`, else `~/Pictures/Screenshots`. `openFolder()` creates it and runs `xdg-open` detached.
  - Unavailable without flameshot (checked once): the dashboard hides its two quick actions (screenshot, which closes the dashboard and waits 400 ms, and the folder). Global shortcuts `mao-shell:screenshot` and `mao-shell:screenshot-folder` (no bind proposed: the user's Print binds already run flameshot). IPC `screenshot`: `status`, `take <region|full>`, `folder`, `open`. Settings section `screenshot`.
- **Files** (`services/files/FileService.qml`, logic in `fileSearchLogic.js`, `COMPONENT_SPECS.md` §19.3):
  - `search(query)`: 200 ms after the last change; a newer query cancels the running one, and stale answers are dropped. `find` runs through `CommandRunner` as `sh -c <fixed script> sh <args>`: the query only reaches it as escaped glob arguments (`-iname`, or `-ipath` when it has `/`), substring and fuzzy (`*a*b*c*`). Hidden files are included; `-xdev`; at most 2000 matches (`head -z`), 50 shown, ranked by whole name, name start, name, path, then fuzzy, fewer folders first.
  - Two passes: the first four folder levels (about 40 ms in a 660,000-entry home), then the whole tree (about 1.5 s), which completes the list. Measured 2026-12-04: first results about 100 ms and complete in about 1.7 s through IPC.
  - `open(path)` accepts only a current result and runs `xdg-open <absolute path>` detached. File names and queries are never logged.
  - `MAO_SHELL_FILES_ROOT` replaces `$HOME` in tests. IPC `files`: `search`, `results`, `open`.
- **Recent files and trash** (`services/files/RecentFileService.qml` with `recentLogic.js`, `TrashService.qml` with `trashLogic.js`; `modules/dashboard/FilesView.qml`, subpanel `files`; `COMPONENT_SPECS.md` §25, 2026-12-06):
  - Recent: `$XDG_DATA_HOME/recently-used.xbel` (GTK and KDE keep it; `MAO_SHELL_RECENT_FILE` overrides), read when the dashboard opens (at most 4 MB, no polling), local `file://` entries only, newest of modified/visited first, then a check that each still exists; 12 shown. Open, open the folder and the file manager go through `xdg-open`.
  - Trash: the home trash only (`$XDG_DATA_HOME/Trash`, freedesktop layout, also Dolphin's; `MAO_SHELL_TRASH_DIR` overrides). gio cannot be used (no gvfs installed). Fixed scripts with names as arguments: list (`info/*.trashinfo` with its file), restore (`mv -n` to the decoded `Path=`, refusing an existing target and relative or `..` paths, parent created), delete one and empty (after `PanelService.confirm`). Every item script refuses names with `/`, `.` and `..` and works only on a `.../Trash` directory; the `directorysizes` line of the item is removed. Trashes of other drives are not shown.
  - IPC `recent` (`refresh`, `list`, `open`, `folder`) and `trash` (`refresh`, `list`, `restore`, `remove`, `empty`; the last two only ask). File names are never logged.
- **Dashboard** (`modules/dashboard/`, `COMPONENT_SPECS.md` §21.3–21.5): the module bar panel `dashboard` (`DashboardPanel.qml`: sidebar, views and subpanels in one tab, size from `dashboard.width`/`height`), opened by the right bar's `dashboard` widget (`DashboardButton.qml`), the global shortcut `mao-shell:dashboard` or IPC (`panels open dashboard <screen>`, `panels view <page id>`).
  - Pages (P5-026): `dashboard.pages` is a list of `{ id, name, icon, header, tiles }`. `general` and `control` are built in (`dashboardLogic.BUILT_IN_PAGES`): they can be renamed, get another icon and have their tiles edited, never be deleted; `normalizePages` puts them back when missing. Pages the user adds get ids `page-N` (at most `PAGES_MAX`, 12). An empty name means the built-in, translated name. Configuration version 3 moved `dashboard.tiles` and `dashboard.header` into the General page (`configLogic.dashboardPages`, `.v2.bak` backup).
  - Every page is a `GeneralView.qml` given its `pageId` through a Binding. `Dashboard.qml` rebuilds the view list only when ids, icons or names change, and `DashboardPanel` matches sidebar entries and views by name (`ScriptModel` with `objectProp`), so editing a page keeps its view.
  - Tiles (`dashboardLogic.TILE_TYPES`, each with the sizes it has a design for) are packed by `dashboardLogic`; a click on a tile (`DashboardBlock.qml`; hover only highlights) opens its detail as a subpanel, reused from `modules/bar/widgets/` through a relative directory import (`qs.modules.bar.widgets` is not a Quickshell module). Tiles whose integration is missing are left out (`GeneralView.shown`: workspaces without Hyprland, brightness without a backlight, battery without a battery).
  - Edit mode (the pencil) edits the page's tiles and, behind "Page", the page itself (`PageEditor.qml`: name, icon from `iconLogic.NAMES`, order, new page, delete own pages with a second click). Its changes come through a `var` signal argument, which turns lists into list objects, so they are copied back to plain JSON before `ConfigService.set`.
- **Settings window** (`modules/settings/`, `services/config/SettingsService.qml`, logic in `settingsLogic.js`; `COMPONENT_SPECS.md` §34.2, §34.4). Decided 2026-12-04: a normal Hyprland window (`FloatingWindow`, class `org.quickshell`, title "mao-shell · Settings" translated), not a panel.
  - The catalogue (`settingsLogic.SECTIONS`) lists the sections and their fields (`toggle`, `choice`, `number`, `text`; a `number` with `slider: true` is shown as a slider and saved when it is released). `validate(path, value, values)` checks options, ranges, lengths, coordinates and the low/critical battery order before `ConfigService.set`, which checks the type again. Settings outside the catalogue cannot be set through the window or its IPC.
  - `SettingsService.apply(path, value)` saves at once (no save button) and returns "" or the translation key of the refusal; the field shows it and keeps the saved value. Text and numbers apply with Enter or when the field loses the focus.
  - `openSection(section, path)` opens the window, on a field when `path` is given, and raises it when it is already open (the foreign toplevel list, `activate()`). Closing it from Hyprland closes it here. Opened from the Launcher search (settings after the first three applications), the dashboard's quick action, the Control Center, the shortcut `mao-shell:settings` and IPC `settings open <section>`; also `close`, `status`, `set <path> <json>`, `search <query>`.
  - `search(query, max)` matches labels, descriptions, section titles and option texts in the current language.
  - Each section has a `group` (`general`, `desktop`, `widgets`; titles `settings.group.*`) and its own icon; the catalogue keeps a group's sections together and the sidebar titles each group. Every field is a card (`SettingField`): short controls (switches, numbers, times, segmented choices and sliders when they fit) sit on the right of its name, the rest below it.
  - The `icons` section edits `icons.base` with `IconEditor.qml`; replacing an icon goes through `IconService.importFile(name, path)`, which reads the file, checks it like any user icon and only then writes `<name>.svg` in the user's icon directory.
  - Field kinds also include `time` ("HH:mm"), `apps` (a list of application names) and `rules` (notification rules, checked with `notificationLogic.withRule`). Lists that pass through a typed QML argument arrive as list objects, so `settingsLogic.list()` turns them into arrays before checking. The applications offered are those in the notification history plus those already listed (`SettingsService.knownApps`).
- **Control tiles** (`modules/control-center/`, `COMPONENT_SPECS.md` §21.5–21.8): the tiles of the Control page, imported by `GeneralView.qml` through a relative directory import (the directory name has a hyphen, so it is not a `qs.` module).
  - `ControlToggles.qml` keeps the quick toggles (`controlLogic.toggles`: Wi-Fi, Bluetooth, Do Not Disturb, keep awake, microphone mute, game mode) and sends each change to its service; `TogglesTile` (QuickToggles) shows them all and `SwitchTile` one.
  - `BrightnessTile` holds a brightness consumer only while shown; `BatteryTile`; `SettingsTile` opens Settings sections (`controlLogic.SETTINGS_SHORTCUTS`); `SettingsAppsTile` lists `ApplicationService.settingsApps` as icons (`SettingsApp.qml`).
  - `DevicePicker.qml` chooses the default output or input in the sound tile; sound, network and Bluetooth tiles name their backend (`controlLogic.backend`, `DashboardBlock.note`).
- **Session** (`services/session/SessionService.qml`, `modules/power-menu/`):
  - `request(name)` is the only way to act: suspend runs directly, and log out, reboot and shutdown go through `PanelService.confirm`.
  - logind is called with `busctl --system` through `CommandRunner`; `CanSuspend` and the like decide what is offered. Log out uses `HyprlandService.exitSession()`.
  - `MAO_SHELL_SESSION_DRY_RUN=1` only logs the actions. `run-nested.sh` always sets it, because logind is the real one there. Tests use `lib/fake_logind.py` on a private system bus.
- **Lock** (`services/session/LockService.qml`, `modules/lock/`, `COMPONENT_SPECS.md` §30, P5-017):
  - `LockService` owns the state and PAM (`PamContext`, service `login` in `/etc/pam.d`; `MAO_SHELL_PAM_DIR` points tests at a directory with a `mao-shell-lock` file using `pam_permit`/`pam_deny`). A custom `configDirectory` with the system service does not work: PAM looks for included services in that directory. `locked` lives in `PersistentProperties` (`reloadableId: maoShellLockState`), so a hot reload does not unlock. It locks only while a lock module is registered (`registerHost`). Signals `aboutToLock()` (before `locked`, for the captures) and `aboutToUnlock()` (before `locked` turns false, so the way out runs while still locked). IPC `lock lock|status` only.
  - `Lock.qml` (global module): `WlSessionLock.locked` follows `LockService.locked || leaving`, never `secure` (a monitor that is off draws nothing). Before locking, `grim -t ppm -o <output>` captures every monitor in parallel into `$XDG_RUNTIME_DIR/mao-shell/lock` (umask 077, temporary files moved into place; deleted after unlocking); grim waits for a frame, so the wait is limited to 800 ms and the monitors not captured start from the wallpaper. `LockSurface.expected` tells each surface from its creation that captures exist, because it learns its screen (and its capture) a moment later. `LockBackdrop.qml` blurs a picture once (MultiEffect) and is faded, never animated per frame. The unlock curtain is a click-through `PanelWindow` per monitor on the overlay layer, namespace `mao-shell-curtain`, created when the lock is confirmed: Hyprland animates new layers in, and the animation is over by the unlock. The bars leave and come back through `ThemeService.revealPalette()`/`releaseColors()`. The power menu hides its buttons while `LockService.entering` and is closed behind the lock. `HyprlandService.lockRequested` carries the shortcut (no import cycle).
  - Tests: `tests/integration/lock-service.sh` with `tests/modules/LockProbe.qml` (types passwords through its own IPC, test only). The transitions were checked by recording frames of a virtual output with grim.
- **Hyprland service** (`services/hyprland/HyprlandService.qml`): all Hyprland-specific code goes here (AGENTS §9).
  - It exposes `focusedScreen`, the focused monitor's name.
  - It registers the global shortcuts in `shortcutLogic.js` (appid `mao-shell`, for example `mao-shell:panel-clock`). Each shortcut acts on the focused monitor.
  - The user binds them. Proposed binds are in `docs/HYPRLAND_INTEGRATION.md` and are never applied automatically.
  - **Workspaces:** `workspaceSnapshot` is a plain copy of `Hyprland.workspaces` (id, name, monitor, active, focused, urgent, window count), rebuilt by a binding from Quickshell.Hyprland's events; nothing is polled.
    - `workspacesFor(screen, minimum)` returns one monitor's model (`workspaceLogic.js`, unit tested). It lists that monitor's numbered workspaces and empty slots for ids that exist on no monitor. The slots cover 1..`minimum`, plus the gaps below its highest id up to 20. Its special workspaces come last. Each entry is `{ key, id, name, label, special, active, focused, occupied, urgent, exists }`.
    - The open special workspace of each monitor comes from the `activespecial` event, and at startup from the monitors' last IPC objects.
    - `focusWorkspace(entry)` is the only way to switch. It validates the id (1..100) or special name (`[A-Za-z0-9_-]{1,32}`) before building the dispatch, because with the Lua configuration (`Hyprland.usingLua`) the dispatch is Lua code: `hl.dsp.focus({ workspace = N })` or `hl.dsp.workspace.toggle_special("name")`.
  - **Active window:** `windowTitle(screen)` is the title of the window last focused on that monitor. It is shown only while the window is on the monitor's visible workspace or its open special workspace; otherwise it is "".
  - IPC `hyprland`: `workspaces <screen>`, `focus <id>`, `toggleSpecial <name>`, `title <screen>`.
  - Without Hyprland its status is `unavailable`, nothing is registered and the models are empty.
- **Bind review** (`services/hyprland/BindService.qml`, P4-029): read only, it never writes the Hyprland configuration.
  - `refresh()` reads `hyprctl binds -j`. With a Lua configuration a live bind's argument is an opaque reference, so the keys of `mao-shell:*` shortcuts come from the configuration files: `MAO_SHELL_HYPR_CONFIG` (the nested session's) or `$XDG_CONFIG_HOME/hypr/hyprland.lua` and the files it `require`s (at most 40), read with `cat`. `shortcutLogic.scanLua` resolves string literals and `local` strings joined with `..`; other key expressions count as bound with unknown keys. With a hyprland.conf configuration the live argument names the shortcut and no file is read.
  - `shortcuts` (`overview`): each shortcut's keys and state: `bound` (a live global bind on those keys), `conflict` (also bound to something else), `inactive` (in the files but not live) or `unbound`. `conflicts`: keys bound twice in the same submap and kind.
  - Nothing is polled: the settings section refreshes when shown, and `HyprlandService` calls `BindService.configReloaded()` on Hyprland's `configreloaded` event.
  - IPC `binds`: `refresh`, `snapshot`. Tested with a fake `hyprctl` (`tests/integration/bind-service.sh`).
  - The type information for `GlobalShortcut` misses its base type, so its linter warnings are suppressed in that file only.
- **System metrics** (`services/system/SystemMetricsService.qml`, logic in `metricsLogic.js`):
  - `coreUsage` is the use per online core. `fans` are the hwmon fans that have turned at least once, since an empty header also reads 0. NVIDIA fans come from `nvidia-smi` in percent.
  - UI uses `MetricsConsumer { active: ... }` instead of calling `acquire` itself. Bar widgets bind it to `visible`, which is false while their bar is hidden or retracted.
  - **Consumers:** `acquire(key)` and `release(key)`. Polling runs only while at least one key is held; with none, nothing is read or run.
  - **CPU:** `cpuUsage`, in percent between two `/proc/stat` samples; idle includes iowait.
  - **Memory:** `memory` `{ totalKb, availableKb, usedKb, usedPercent }`, where used is `MemTotal − MemAvailable`.
  - **GPU:** `gpus` from `nvidia-smi --query-gpu=…` through `CommandRunner`, with backoff after failures; `[N/A]` fields are null.
  - **Temperatures:** `temperatures` `[{ id, kind, label, celsius }]`.
    - The CPU reading is coretemp "Package id 0", else k10temp Tctl/Tdie, else zenpower, else acpitz.
    - Each NVMe drive shows its "Composite" sensor; amdgpu shows "edge"; NVIDIA comes from `nvidia-smi`.
    - Sensors are discovered once and then read per file. Board and chipset sensors are not shown by default.
  - Each metric has its own status: `idle`, `ready`, `unavailable` or `error`. A missing `nvidia-smi` makes only the GPU `unavailable`.
  - IPC `metrics`: `snapshot`, `acquire <key>`, `release <key>`.
- **Brightness** (`services/system/BrightnessService.qml`, logic in `brightnessLogic.js`), for backlights in `/sys/class/backlight` (laptop panels); external monitors without a backlight device are not covered (DDC/CI would need a new dependency).
  - `devices`: `[{ name, value, max, fraction }]`. Without a backlight the status is `unavailable` and the Control Center hides the block.
  - Reading: one fixed `grep` over the backlight directory through `CommandRunner`, at start and every 2 s while a consumer is held (`acquire(key)`/`release(key)`), so keys and other tools are followed.
  - `set(name, fraction)`: logind's `Session.SetBrightness` with `busctl --system`, as the user (no root, udev rule or extra tool). Requests made while one runs are merged; only the newest is sent. The lowest step a slider can ask for is 1, never 0. A failure sets `errorString` and the value is read again.
  - `MAO_SHELL_SYSFS_ROOT` (tests, `run-nested.sh --fake-power`) replaces `/sys` for reading only.
  - IPC `brightness`: `snapshot`, `set <device> <percent>`, `acquire <key>`, `release <key>`.
- **Disk cleanup** (`scripts/cleanup.sh`, `services/system/CleanupService.qml`, logic in `cleanupLogic.js`, `COMPONENT_SPECS.md` §42, P7-001):
  - The script measures and removes, from a fixed list of names (`describe`): level, owner, folders and the programs that must not be running. A new category goes there, in `cleanupLogic.IDS` and in the texts `cleanup.item.<id>`. It never takes a path. Folders are emptied with `find -xdev -delete`, which does not follow links.
  - The service scans only when asked. The user's categories run after `PanelService.confirm`; those of the system open a terminal, where the script asks again and `sudo` takes the password. Freed bytes are the difference of two measurements, added to `$XDG_STATE_HOME/mao-shell/cleanups.tsv` (time, name, bytes) also from the terminal; the service watches that file.
  - The interface: `modules/dashboard/CleanupView.qml` (subpanel `cleanup`), `CleanupMap.qml`, `CleanupRow.qml`, `CleanupBar.qml`, `CleanupBox.qml`, `CleanupSection.qml` (opens and closes), `CleanupLargeFiles.qml`, `CleanupHistory.qml` and `CleanupTile.qml`; the bar widget (`modules/bar/widgets/Cleanup.qml`) opens the same view as the module panel `cleanup` (`CleanupPanel.qml`): a widget's own panel would close when its confirmation opens. `cleanupLogic.map` gives the squares and their size as one value: as two bindings, new sizes with the old square made millions of items. While cleaning, the script's `progress` lines (`CommandRunner.lines`) lower `CleanupService.left`, which empties the squares. Their colours are `ThemeService.categoryColors` (`themeLogic.categoryColours`: the palette's, as far apart as it allows), by `COLOUR_ORDER`.
  - Large files: `cleanup.sh large` lists them (ended by a null, as names may hold anything) and `discard` moves them with `gio trash`. It checks each path again by itself (`is_large`: inside the home, not hidden, no link on the way, the size), and takes none if one is refused. Names are never logged. They are not in the history: nothing is freed until the trash is emptied.
  - `MAO_SHELL_CLEANUP_ROOT` replaces the disk (`home/`, `var/`) without `sudo`; the nested session and the tests set it. pacman, paccache and journalctl are then not used, unless `MAO_SHELL_CLEANUP_STUBS=1` says that stand-ins are in the PATH. IPC `cleanup scan|list|contents|large|discard|clean`.
- **Power** (`services/system/PowerService.qml`, logic in `powerLogic.js`), through `Quickshell.Services.UPower`; event-driven, nothing is polled:
  - `battery`: null without a laptop battery, else `{ percent, state, charging, onBattery, timeToEmpty, timeToFull, count }`. With more than one battery it uses UPower's combined display device. Quickshell gives `percentage` as 0..1.
  - `runningOnBattery`: AC disconnected. (A property named `onBattery` would be read by QML as a signal handler.)
  - Low battery alerts: one notification through `notify-send`, to whatever notification daemon the session has, when the level reaches `power.lowPercent` (default 15) and again at `power.criticalPercent` (default 5), only while discharging. Charging re-arms them; `power.alerts: false` turns them off.
  - Status: `initializing` for 3 s, then `ready` when UPower answers, else `unavailable`.
  - IPC `power`: `snapshot`. Tests use `lib/fake_upower.py` and `lib/fake_logind.py` (which also answers `SetBrightness`) on a private system bus.
- **Audio** (`services/audio/AudioService.qml`, logic in `audioLogic.js`), through `Quickshell.Services.Pipewire`. Event-driven, nothing is polled; WirePlumber stays the authority:
  - `sink` and `source`: the default output and input as `{ id, name, description, volume, muted }`, or null. Volume and mute are null until the node is bound (`PwObjectTracker` on both defaults). A volume set louder than 100 % by another tool is reported as it is.
  - `sinks` and `sources`: every device (application streams excluded) as `{ id, name, description, isDefault }`.
  - Requests: `setVolume(kind, 0..1)` (clamped, never above 100 %), `setMuted`, `toggleMute` and `setDefault(kind, nodeName)` (only a device of the same kind, written as the preferred default). They return `true` when sent; the state changes only when PipeWire reports it.
  - Status: `initializing`, `ready`, or `unavailable` when no daemon answers within 5 s or the connection is lost. Quickshell reconnects by itself when PipeWire returns. Without a daemon Quickshell logs its own `ERROR ... Failed to connect pipewire context`.
  - IPC `audio`: `snapshot`, `setVolume <sink|source> <0.4|40%|+5%|-5%>`, `setMuted <kind> <true|false>`, `toggleMute <kind>`, `setDefault <kind> <node name>`.
- **Media** (`services/media/MediaService.qml`, logic in `mediaLogic.js`), through `Quickshell.Services.Mpris`, with no per-player code:
  - `players`: `[{ id, identity, desktopEntry, title, artist, album, artUrl, state, lengthSeconds, canControl, canPlay, canPause, canTogglePlaying, canGoNext, canGoPrevious, canRaise, canSeek }]`. `id` is the D-Bus name. `state` is `playing`, `paused` or `stopped`. playerctld (`org.mpris.MediaPlayer2.playerctld*`) is left out, because it re-exports another player. `artUrl` keeps only `file:///` and `http(s)://` URLs (at most 4096 characters), else `""`.
  - **Active player** (`activeId`, `active`): the one chosen with `select(id)`, until it goes away or another starts playing; else, among playing players the most recently active one, else the most recently active of all. A player becomes recently active when it appears, changes playback state or changes track.
  - **Requests:** `play`, `pause`, `togglePlaying`, `next`, `previous`, `raise` take a player id, where `""` means the active player. A request is sent only if the player reports `canControl` (not needed by `raise`) and the matching capability. They return `true` when sent; the state changes only when the player reports it.
  - `seek(id, seconds)`: kept inside the track; needs `canSeek`. IPC `seek <id or ""> <seconds>`. The dashboard sends it once, on release (`committed`).
  - `position(id)`: seconds played, or null. MPRIS does not announce it as it advances, so the media dashboard reads it once per second while open.
  - Status is always `ready`: no players is a normal state.
  - IPC `media`: `snapshot`, `play|pause|togglePlaying|next|previous|raise|select|position <id or "">`.
- **Network** (`services/network/NetworkService.qml`, logic in `networkLogic.js`), through `Quickshell.Networking` (NetworkManager is its only backend), and addresses through iproute2. Controls and traffic:
  - **Wi-Fi:** `wifiNetworks`, `sortedWifi`; `setWifiEnabled`, `connectWifi(name, password)`, `disconnectWifi`, `forgetWifi`. They return `""` when sent, else the reason. One `request` at a time; it settles on the reported state, and the last `failure` keeps its reason. Quickshell lists unknown networks only while scanning.
  - **Passwords** are never logged, stored or accepted by IPC. Tests use `tests/modules/NetworkProbe.qml`.
  - **Consumers:** `NetworkConsumer { traffic; scan }`. Traffic comes from `/proc/net/dev` every `metrics.intervalMs`, only while consumed.
  - **Aliases:** `network.aliases` (`[{ id, name }]`), through `displayName` and `setAlias`. NetworkManager is never changed.
  - **VPN:** `vpns`, from the link kind (`ip -d`). State only.
  - `connectivity`: `unknown`, `none`, `portal`, `limited` or `full`.
  - `devices`: `[{ name, type, state, connected }]`, with `type` `wired` or `wifi`. Quickshell 0.3.2 lists only Ethernet and Wi-Fi devices: VPN, tun and bridge devices do not appear.
  - **Primary connection** (`primary`): the first connected device, wired before Wi-Fi, then by interface name: `{ type, device, name, signal, linkSpeed }`. `name` is the SSID for Wi-Fi. For wired it is the profile name when the device has exactly one profile, else the interface name, because Quickshell does not say which of several profiles is active. `signal` is a percentage (Wi-Fi only) and `linkSpeed` is in Mb/s (wired only). `ipv4` and `ipv6` are the device's first global addresses, or `null`.
  - `wifi`: the first Wi-Fi device, `{ device, enabled, hardwareEnabled, state, connected, network, signal }`, or `null` without one.
  - Status: `ready`, or `unavailable` when NetworkManager was not running at startup. Quickshell chooses its backend once, so the shell has to restart. If NetworkManager stops later, the devices disappear and `primary` becomes `null`. Interface, profile and network names are never logged.
  - **Addresses** (`interfaces`): `[{ name, state, ipv4: ["a.b.c.d/nn"], ipv6: [...] }]` for every interface except loopback, VPN and tun included, with global addresses only. Read with `ip -j address show` (`CommandRunner`) at startup and after each `ip monitor address` line (`CommandStream`, debounced 200 ms). Names and addresses are validated in `parseAddresses`. `addressStatus`: `initializing`, `ready`, `unavailable` (no `ip`) or `error` (unexpected output). It does not depend on NetworkManager.
  - Not exposed: traffic (Phase 4, with the dashboard), and VPN state beyond the interface's addresses.
  - IPC `network`: `snapshot`.
- **Bluetooth** (`services/bluetooth/BluetoothService.qml`, logic in `bluetoothLogic.js`), through `Quickshell.Bluetooth` (BlueZ on the system bus):
  - `adapter`: the default adapter, `{ id, name, enabled, state, discovering, discoverable, pairable }` or `null`. `state` is `disabled`, `enabled`, `enabling`, `disabling` or `blocked` (rfkill).
  - `devices`: paired or connected devices, `[{ address, name, type, icon, category, state, connected, paired, trusted, battery }]`. `type` is mapped from BlueZ's icon (`headset`, `mouse`, `phone`, …, else `other`) and `category` from the type (`CATEGORIES` in the logic: `audio`, `input`, `other`). `battery` is a percentage, or `null` without `Battery1`. Connected devices come first, then by name. `connectedCount` counts them.
  - `nearby`: discovered, unpaired devices that have a name. BlueZ discovers only while a `BluetoothConsumer { scan: true }` exists; the dashboard asks for it only in its search.
  - **Requests:** `setEnabled(bool)`, `connectDevice`, `disconnectDevice` and `removeDevice` (address). Refused with a logged reason (`refusal`). They return `true` when sent. One `request` at a time (power replaces it); it settles on the state BlueZ reports, and the last `failure` is `{ action, address, reason }`. A failed connect shows only as `connecting` → `disconnected`.
  - **Pairing:** `pairDevice`, `answerPairing`, `cancelPairing` and `pairing` (`{ address, prompt: { kind, code }, paired }`). Quickshell 0.3.2 has no BlueZ agent, so `PairingAgent.qml` runs `bluetoothctl --agent KeyboardDisplay` (bluez-utils) for one pairing only and answers through stdin; `pairingLogic.js` reads its output (recorded from 5.88). Its output is not a stable interface: a change there makes a pairing fail or time out, nothing else. Answers are validated, never logged, and `XDG_CACHE_HOME=/dev/null` keeps them out of bluetoothctl's history. Stopping it cancels the pairing. The device is then trusted and connected by the same process: pairing opens only the link, which counts as connected but has no profiles (Quickshell refuses to connect it) and soon drops.
  - **Pairing limits:** only pairings started in mao-shell (it is not the default agent); bluetoothctl's default adapter; legacy questions without the device's name are taken as the chosen device's. Without bluetoothctl `pairingAvailable` is false.
  - Status: `initializing` for up to 3 s, then `ready` with an adapter, else `unavailable`. Quickshell connects to BlueZ once at startup, so after a start without BlueZ the shell has to restart. When BlueZ stops cleanly, its adapter is removed and the status becomes `unavailable`. Device names and addresses are never logged.
  - IPC `bluetooth`: `snapshot`, `setEnabled <true|false>`, `connect <address>`, `disconnect <address>`, `cancelPairing`. Pairing and removal are not in IPC.
- **Updates** (`services/updates/UpdateService.qml`, logic in `updatesLogic.js`): `checkupdates --nocolor` for the official repositories (pacman-contrib, which syncs a temporary copy of the databases) and `yay -Qua --color never` for AUR. Neither needs root, and nothing is ever installed:
  - `official` and `aur`: `{ status, count, packages: [{ name, from, to, ageHours }], checkedAt }`.
    - `status` is `unknown`, `ok`, `failed` (the packages keep the last valid result) or `unavailable` (the tool is missing).
    - `ageHours` is yay's age of the AUR package; official packages get none (§17.3).
    - `checkupdates` exit 2 and a silent `yay` exit 1 mean no updates.
  - `count` counts distinct names across both sources. `checkFailed` is the indicator's red state. `lastCheck`, `nextCheck` and `checking` describe the schedule.
  - **Schedule:** every 3 h, with a 2-minute timeout per tool. After a failure the check is retried after 15 minutes, doubling up to 3 h. A due check waits 5 s after startup. `check()` checks now, and is refused while a check is running. The tools are looked up again before every check, so an installed or removed tool is noticed.
  - **Cache:** `$XDG_CACHE_HOME/mao-shell/updates.json` (version 1) holds the last result, the statuses, `lastCheck` and the failure count, so a restart does not check again before it is due. Cached package entries are validated again on load.
  - **Manual update:** `openTerminal()` opens the detected terminal (`ApplicationService.runInTerminal`) with `yay -Syu`, or `sudo pacman -Syu` without yay. Both ask before installing. The process is detached, so a shell restart never stops an update. `openError` is the translation key of why it could not open.
  - pacman's log is watched (never read): 15 s after its last change the updates are checked again, so an update made anywhere is noticed.
  - IPC `updates`: `snapshot`, `check`, `openTerminal`.
- **Notifications** (`services/notifications/NotificationService.qml`, logic in `notificationLogic.js`), through Quickshell's `NotificationServer`:
  - **Safety gate:** Quickshell's server claims `org.freedesktop.Notifications` as soon as it exists, and claims it again whenever the name becomes free. So the server is created only when both conditions hold:
    - the shell is on a private session bus: `MAO_SHELL_PRIVATE_BUS=1`, and a bus address different from `MAO_SHELL_USER_BUS`, which `run-nested.sh --private-bus` sets;
    - `NameHasOwner` (through `busctl`) says the name is free.

    Otherwise the status is `disabled`, `busy` (with the owner's process name, never fought over) or `unavailable` (no `busctl`). Serving the user's real session is the production switch, which needs authorization (`COMPONENT_SPECS.md` §22.1).
  - `notifications`: the active ones, `[{ id, appName, appIcon, summary, body, urgency, actions: [{ id, text }], expireTimeout, expiresInMs, resident, transient, desktopEntry, image, time }]`.
  - **Expiry** (§22.4): a timeout the application sets above 0 is honoured. `0` means never. Otherwise normal and low notifications last 5 s and critical ones 10 s. One timer per notification is restarted when the notification is replaced (same id). While `held` (the pointer is over the cards) nothing expires, and the timers start again afterwards.
  - `popups`: the active ones that show a card; the others were silenced by Do Not Disturb or `notifications.popups` when they arrived. `NotificationCards` (in the bar frame, on the focused monitor) shows one card per application, at most `notifications.maxCards`.
  - **Kind and importance:** `kind` (`info`, `warning`, `error`) comes from the category (`*.error`, `email.bounced`) or the icon name, never from the text, and decides the looks; an error lasts 10 s by default. `urgency` is the importance: time and Do Not Disturb. Rules by application (`notifications.rules`, `[{ app, urgency, kind }]`, `setRule`, IPC `setRule`) win over both.
  - **Untrusted content:** texts are bounded, without control or bidirectional characters, and shown as plain text. Images come only from Quickshell's providers or local files, decoded at a bounded size.
  - **On disk:** `$XDG_STATE_HOME/mao-shell/notifications.json`, mode 600, seven days, bodies included, only while the server runs. Transient notifications are not kept. Entries of an earlier session have id 0.
  - **Do Not Disturb** (`DoNotDisturbService.qml`, `dndLogic.js`; settings `notifications.dnd`): `turnOn`, `turnOnFor(minutes)`, `turnOnUntilTomorrow`, `turnOff` (also skips the rest of a scheduled period), `setScheduled`, `toggleException`. Critical notifications (`allowCritical`) and excepted applications still show a card. IPC `doNotDisturb`: `status`, `set <on|off|minutes>`.
  - `history`: the last 500 notifications, newest first, `{ id, appName, summary, body, urgency, time, read, closed }`. `closed` is `null`, `expired`, `dismissed` or `closed` (by the application). `unreadCount` counts the unread ones.
  - **Requests:** `dismiss(id)`, `invokeAction(id, actionId)` (non-resident notifications close afterwards), `dismissApp(appName)`, `markAllRead()`, `clearHistory()`, `removeEntry(entry)`, `removeApp(appName)`.
  - Summaries and bodies are never logged; only ids, application names, urgency and close reasons.
  - IPC `notifications`: `snapshot`, `dismiss <id>`, `invokeAction <id> <action>`, `markAllRead`, `clearHistory`.
- **Tray** (`services/tray/TrayService.qml`, logic in `trayLogic.js`), through Quickshell's `SystemTray` (StatusNotifierItem, menus through `com.canonical.dbusmenu`):
  - **Safety gate:** Quickshell registers its own `org.kde.StatusNotifierWatcher` when the name is free, and otherwise joins the existing watcher as a host without taking the name over. So the tray starts on a private session bus (same rule as notifications), or on another bus only when `NameHasOwner` says a watcher already exists. Otherwise the status is `noWatcher`; becoming the watcher of the real session is part of the production switch and needs authorization. The owner is checked once at startup.
  - `items`: `[{ key, id, title, status, category, icon, tooltipTitle, tooltipDescription, hasMenu, onlyMenu, shown }]`. `key` is the application id, with `#2`... for repeated ids. Texts are bounded and stripped of control characters and markup; icons are only Quickshell image URLs or local files.
  - **Visibility:** `tray.hidden` (application ids) and `tray.showPassive` (default `false`, as the StatusNotifierItem spec suggests). `shown` is false for hidden items and passive ones; `setHidden(id, hide)` changes `tray.hidden`.
  - **Requests:** `activate`, `secondaryActivate`, `scroll(key, delta, horizontal)` and `menu(key)` (a handle for `QsMenuOpener`). `entries(opener)` gives plain entry summaries (`text` without access-key underscores, `icon`, `enabled`, `separator`, `button`, `checked`, `hasChildren`).
  - Titles and tooltips are never logged.
  - IPC `tray`: `snapshot`, `activate`, `secondaryActivate`, `scroll`, `setHidden`, `menu <key>`, `submenu <index>`, `trigger <index>`, `triggerSubmenu <index>`.
- **Assistant** (`services/assistant/AssistantService.qml`, logic in `assistantLogic.js`, P6-001), through `scripts/assistant.sh` and `curl`:
  - One adapter for the chat completions format with streaming. `BACKENDS` holds DeepSeek, Ollama, LM Studio and a custom address; settings `assistant.backend`, `url`, `model` ("" for the backend's own) and `thinking`. DeepSeek thinks unless it is told not to, so `thinking` is always sent to it, and only to it.
  - **Key:** in the secret service through `secret-tool`, one for each host, so that it never reaches another address. Without a service that keeps secrets (`org.freedesktop.secrets` on the bus; `secret-tool` alone is not enough) it is in `$XDG_STATE_HOME/mao-shell/assistant-keys`, readable only by the user, and Settings says so. It goes in and out through stdin and a file descriptor, never as an argument; it is not sent over http except to this machine. `AssistantKeyEditor.qml` (field kind `assistantKey`) is its only input. IPC cannot set it.
  - **Request:** the body goes through stdin (`CommandRunner.input`), so that a conversation is not in the list of processes. Addresses are `https`, or `http` on this machine and the home network; the logic and the script both check it. Redirections and the user's `.curlrc` are not followed.
  - Conversations, keys and the backend's words are never logged. The conversation is in memory only (kept on disk in P6-002). A wrong key's message is not shown, as it may repeat part of it.
  - `MAO_SHELL_SECRET_TOOL` replaces `secret-tool`; the tests always set it, so that they never read the user's keyring.
  - Conversations (P6-002, `conversationLogic.js`): `$XDG_STATE_HOME/mao-shell/assistant/conversations.json` in a directory of mode 700, 50 at most, written after each question and answer while `assistant.keep` is on. Turning it off deletes nothing. IPC `assistant conversations` gives titles only.
  - Panel (`modules/assistant/`): `Assistant.qml` registers the module panel `assistant` (widget `assistant`, shortcut `mao-shell:assistant`), `AssistantPanel.qml`, `AssistantHistory.qml`, `AssistantMessage.qml`, `ScreenButton.qml`; colours, figures and room in `assistantLook.js`. The screen is dark with its own colours, so its parts take `colours` instead of theme tokens.
  - The model's words are not trusted: `answerLogic.js` escapes HTML and turns pictures into links (Qt would fetch them), and only http(s) links open. Qt's Markdown links cannot change colour, so `AssistantMessage` reads the Markdown in a hidden `TextEdit`, switches it to rich text and shows the recoloured HTML.
  - Mascot (`Mascot.qml`): `mascot.frag` draws, four samples a side for each terminal character, what each one shows, and `terminal.frag` writes them. The characters are `assets/assistant/<character>/{calm,asleep,speaking,open}.svg` (1120x1000; white and red pieces, black gaps, cyan lit eyes: the shader changes the colours). A new character is one more directory, its name in `settingsLogic.js`, `AssistantPanel.qml` and the widget, and an icon `assistant-<character>`. It runs at 30 frames a second while the panel is open, and not at all with reduced motion.
- **Weather** (`services/weather/WeatherService.qml`, logic in `weatherLogic.js`), through `curl` (argument array, HTTPS only, 15 s, 1 MB at most):
  - **Details:** humidity, wind (speed, direction as a compass point, gusts; mph with Fahrenheit), pressure, cloud cover, UV index with the WHO level, visibility, today's precipitation sum, sunrise and sunset, from the same request. Each is bounded and null when missing; the card shows only the present ones, three per row.
  - **Providers:** Open-Meteo for the forecast (`weather.provider`; a new provider is an entry of `PROVIDERS` with `url()` and `parse()`), ipwho.is for IP geolocation and Open-Meteo's geocoding for a city. No API keys.
  - **Location** (`COMPONENT_SPECS.md` §16.4): with `weather.autoLocate` (default `true`), IP, then the last resolved location, then the manual settings; otherwise `weather.coordinates` (`"41.39, 2.17"`), else `weather.city`. An IP location is reused for a day, a city until it changes. Coordinates are rounded to two decimals. A location that no longer fits the settings is resolved again at startup.
  - **Schedule:** every 30 minutes after a success; after failures 5 minutes, doubling up to 30. A due update waits 3 s after startup. Opening a view never requests. `refresh()` is refused while updating or within a minute of the last attempt. Data older than one hour is `stale`.
  - **States:** `loading`, `ready`, `offline` (curl could not reach the host) and `error` keep the last data; also `noLocation`, `unavailable` (no curl) and `disabled` (`weather.enabled`). `weather.units` is `celsius` or `fahrenheit`; settings apply live.
  - **Cache:** `$XDG_CACHE_HOME/mao-shell/weather.json`, mode 600, with the location and the last data, validated on load. The location is never logged, and IPC gives only its name and source.
  - **Tests and development:** `MAO_SHELL_TEST_WEATHER_URL` replaces the hosts, only with `http://127.0.0.1:<port>`. The integration harness and `run-nested.sh` point it at a closed port, so no test or development run reaches the real services unless `run-nested.sh --real-weather` is given. `MAO_SHELL_WEATHER_CACHE_DIR` gives development runs their own cache.
  - IPC `weather`: `snapshot`, `refresh`.
- **Widgets:**
  - `workspaces` (`Workspaces.qml`, both orientations, setting `minimum`, default 5, range 0..20): the monitor's workspaces as rounded segments. States differ by shape and weight, not only colour:
    - active: twice as long, with a 2 px primary outline and a bold label;
    - occupied: filled;
    - empty: smaller, outline only, with a muted label;
    - special: square corners, labelled with its name (the first letter on vertical bars);
    - urgent: an error-coloured outline.
    - Segments are keyed by workspace (`ScriptModel` of keys), so a change animates in place with `durationFast`. A click calls `HyprlandService.focusWorkspace`.
  - `window-title` (`ActiveWindow.qml`, horizontal only, settings `maxWidth` 360 and `minWidth` 80): elided in the middle to `min(maxWidth, room)`. It is hidden, with width 0, when there is no window or less than `minWidth` of room.
  - Both are in the top bar's center section by default.
  - `clock`: `SystemClock`, no polling timer.
  - Its `format` setting is a Qt date/time format, default `HH:mm`, limited to date and time letters and separators.
  - On vertical bars each group is shown on its own line.
  - It is placed at the end of the top bar by default.
  - Its panel (`COMPONENT_SPECS.md` §16.2) shows the time with seconds, the weekday and the date, a month calendar (`CalendarView.qml`: six weeks from the locale's first weekday, today filled, arrows to change month, a click on the month's name returns to today's) and the weather card (`WeatherCard.qml`: now, eight hours, five days, place, age and a refresh button; without data it says why).
  - `tray` (`Tray.qml`, both orientations, no settings; on the right bar by default): one icon per shown item. Left click activates the item (or opens its menu when it is only a menu), middle click is the secondary action, right click opens its menu and the wheel scrolls. An item that needs attention gets a warning outline. Hidden and passive items stay behind a chevron. The menu (`TrayMenu.qml`) is drawn in the bar's panel, not as a native menu, with submenus in place, check marks and radio states, and a last row that hides or shows the item. With no items the widget takes no space.

---

## 12. Accessibility and Interaction Consistency

Accessibility must be considered from the beginning of component development.

### Rules

- Interactive elements must have meaningful focus behavior.
- Keyboard navigation must be supported wherever practical.
- Focus states must be visible.
- Text must remain readable across supported visual profiles.
- High-contrast mode must be supported where practical.
- UI scaling and text scaling must be handled independently.
- Reduced-motion mode must be respected.
- Disabled, loading, error, and active states must be visually distinguishable.
- Hover must never trigger destructive or irreversible actions.

Interaction patterns should remain consistent across modules.

For example, clicking an audio icon may toggle mute, while hovering only previews information. This distinction must be preserved consistently.

---

## 13. Error Handling and Module Isolation

Errors must be handled explicitly and must not unnecessarily propagate through the entire shell.

### Rules

- Every service must handle unavailable dependencies.
- Every asynchronous operation must have an error path.
- Modules must expose their operational status where appropriate.
- Errors must be logged with enough context to diagnose them.
- User-facing errors must be concise and understandable.
- Repeated failures must not generate unbounded logs or notifications.
- Recoverable services should support controlled retries or restarts.
- A failed optional module must not prevent unrelated modules from working.

Never silently ignore errors or pretend that a failed operation succeeded.

---

## 14. Security and System Safety

mao-shell operates with the permissions of the logged-in user and must not unnecessarily elevate privileges.

### Rules

- Never request root privileges for normal shell functionality.
- Never execute arbitrary commands from untrusted input without validation and authorization.
- Never interpolate user input into shell commands.
- Do not expose sensitive information in logs.
- Protect stored credentials and tokens.
- Do not modify Hyprland configuration silently.
- Do not overwrite existing user configuration without a backup.
- Require explicit authorization for sensitive or destructive operations.
- Keep system-changing operations separate from ordinary UI interactions.
- Show meaningful feedback when an operation is running or requires authorization.

Future assistant integrations must follow least-privilege principles and distinguish between proposed, authorized, and executed actions.

---

## 15. Install and Maintenance Script Contract

The following scripts must follow consistent safety rules:

```text
scripts/
├── install.sh
├── uninstall.sh
├── update.sh
├── mao-shell.sh
└── check.sh
```

All scripts must be:

**Idempotent**
- Running them repeatedly must not create duplicate configuration or processes.

**Dry-run capable**
- Provide a way to preview changes without applying them.

**Backup-safe**
- Preserve existing user configuration before modifying it.

**Non-destructive**
- Never delete or overwrite Waybar, Rofi, Hyprland, or other existing user configuration without explicit authorization.

**Transparent**
- Clearly report the operations being performed.

**Failure-aware**
- Return non-zero exit codes when an operation fails.

**Reversible**
- Provide recovery or uninstall procedures wherever applicable.

Installation must operate primarily within the user's home directory and must not assume that the system is in a clean or default state.

---

## 16. Incremental Feature Development

Features must be implemented and validated incrementally.

Do not attempt to build the entire shell before validating its foundational architecture.

### Development workflow

1. Inspect the relevant existing code and system environment.
2. Identify dependencies and integration requirements.
3. Define the module's public interface.
4. Implement the smallest useful version.
5. Validate functionality independently where practical.
6. Integrate it with the shell.
7. Test interactions with existing modules.
8. Document limitations and remaining work.

### Completion requirements

A feature is not considered complete until:

- Relevant checks and tests pass.
- The full shell starts successfully.
- Hot reload works where applicable.
- The feature behaves correctly in its target environment.
- Errors and unavailable dependencies are handled.
- Relevant documentation is updated.
- Manual compositor-dependent tests are documented when automated testing is insufficient.

Do not migrate to the next major feature while unresolved problems in the current foundation would compromise it.

---

## 17. Documentation and Code Maintainability

Code must remain understandable to developers and future agents.

### Rules

- Use clear and consistent naming.
- Keep files focused on one responsibility.
- Avoid excessively large QML components.
- Document non-obvious behavior and architectural decisions.
- Document public service interfaces.
- Keep comments useful and accurate.
- Remove obsolete code and dead functionality.
- Avoid unnecessary abstractions and duplicated implementations.
- Update documentation when behavior or architecture changes.

Documentation must describe the actual implementation, not an intended or hypothetical one.

---

## 18. No Speculative Technologies or Dependencies

The default implementation stack is:

- Quickshell.
- QML.
- JavaScript.
- Existing system services and interfaces.

Do not introduce additional technologies without a concrete technical requirement.

Examples of additions that require justification include:

- C++ plugins.
- Compiled resource bundles.
- `.ui` files.
- Compiled translation systems.
- Additional background daemons.
- New systemd services.
- Additional external dependencies.
- Separate processes for functionality already provided by Quickshell or existing system services.

Before introducing a dependency:

1. Verify that the requirement cannot be met cleanly with the existing stack.
2. Inspect available native APIs and installed system capabilities.
3. Evaluate maintenance and runtime costs.
4. Explain why the dependency is necessary.
5. Prefer the simplest solution that meets the requirement.

Do not add technology merely because it is commonly used in other desktop shells.

---

## 19. Architectural Decision Principle

When multiple implementations are possible, prioritize them in this order:

1. Correctness and system safety.
2. Compatibility with the actual target environment.
3. Clear separation of responsibilities.
4. Reuse of existing services and infrastructure.
5. Modularity and maintainability.
6. Runtime performance and resource efficiency.
7. Simplicity and minimal dependencies.
8. Visual consistency and user experience.

Avoid optimizing for hypothetical future requirements at the expense of the current implementation.

Architecture should evolve when real requirements justify it, not through speculative complexity.

---

## 20. Canonical Repository Structure

This section is the single source of truth for the repository layout. `AGENTS.md` §5, `COMPONENT_SPECS.md` §4 and the skills reference it and must not define a competing tree.

```text
mao-shell/
├── shell.qml
├── core/
├── modules/
│   ├── bar/
│   ├── launcher/
│   ├── wallpaper/
│   ├── dashboard/
│   ├── control-center/
│   ├── power-menu/
│   ├── notifications/
│   ├── media/
│   ├── clipboard/
│   ├── files/
│   ├── lock-screen/
│   ├── settings/
│   └── assistant/
├── components/
│   ├── buttons/
│   ├── cards/
│   ├── panels/
│   ├── popups/
│   ├── icons/
│   ├── inputs/
│   ├── indicators/
│   ├── controls/
│   ├── layouts/
│   ├── motion/
│   └── text/
├── services/
│   ├── applications/
│   ├── theme/
│   ├── config/
│   ├── panels/
│   ├── hyprland/
│   ├── audio/
│   ├── network/
│   ├── bluetooth/
│   ├── notifications/
│   ├── media/
│   ├── clipboard/
│   ├── assistant/
│   ├── weather/
│   ├── files/
│   ├── layout/
│   ├── wallpaper/
│   ├── updates/
│   ├── tray/
│   ├── session/
│   ├── activity/
│   ├── usage/
│   ├── system/
│   └── assistant/
├── config/
│   ├── defaults.json
│   ├── modules/
│   ├── profiles/
│   └── shortcuts/
├── assets/
│   ├── icons/
│   ├── fonts/
│   └── sounds/
├── translations/
├── themes/
│   └── sddm/mao-shell/
├── scripts/
│   ├── install.sh
│   ├── uninstall.sh
│   ├── update.sh
│   ├── mao-shell.sh
│   ├── check.sh
│   └── run-nested.sh
├── tests/
├── docs/
│   ├── screenshots/
│   └── validation/
├── ai_docs/
│   └── skills/
├── .claude/
│   └── skills -> ../ai_docs/skills
├── README.md
├── LICENSE
├── VERSION
├── opencode.json
├── AGENTS.md
├── CLAUDE.md
├── ROADMAP.md
├── TASKS.md
├── TASKS_ARCHIVE.md
├── COMPONENT_SPECS.md
├── DESIGN_PATTERNS.md
└── CHANGELOG.md
```

### Placement rules

- The layout is flat. "Core UI" and "feature components" are conventions expressed through the dependency rules in §4 and §2, not through extra directories.
- Listed directories are reserved locations. Create a directory only when the phase that needs it begins, and only with content.
- `core/` holds shell infrastructure only: the module and bar widget registries (`moduleRegistry.js`, `widgetRegistry.js`), module loading and failure isolation (`ModuleLoader.qml`), per-monitor scopes (`ScreenScopes.qml`, `ScreenScope.qml`, §11) and the command runner that services use for external commands (`CommandRunner.qml`, `commandLogic.js`, §9). It contains no feature logic, no visual components and no integration with a specific system service.
- Typography, spacing, radius and animation tokens belong to `services/theme/`, not to `components/`.
- Hardware metrics and sensors belong to `services/system/`.
- `docs/HYPRLAND_INTEGRATION.md` lists proposed changes to the user's Hyprland configuration (binds, layer rules). Nothing in it is applied without authorization.
- `services/panels/` owns shared panel state: which panel is open, on which monitor, and in which mode. It is UI state shared by every module that opens panels, so it follows the service convention (§7) instead of living in one module (decided 2026-12-01, P2-007).
- The settings interface belongs to `modules/settings/`.
- Wallpaper images are user data. They are not stored in the repository; the wallpaper module scans the user's configured directory.
- `translations/` holds JSON translation files loaded through the configuration service (`COMPONENT_SPECS.md` §34.9).
- `assets/sounds/` is reserved. Its format is pending (`COMPONENT_SPECS.md` §31.1).
- `config/wallust/` holds the mao-shell Wallust template source (§6). It is installed into the user's Wallust templates directory, never read by the shell directly.
- `VERSION` holds the single SemVer version string (`COMPONENT_SPECS.md` §41), without the `v` prefix. It was created with `v0.1.0`.
- `opencode.json` is the OpenCode entry point. Like `CLAUDE.md`, it only points to the project documents.
- Validation documents belong in `docs/validation/`. Large evidence artifacts (screenshots, benchmarks, raw logs) are stored outside the repository in `~/.local/share/mao-shell/evidence/` and are never committed.
- Exception (user request, 2026-12-04): a few showcase screenshots for the README live in `docs/screenshots/<date>/`. They come from the nested session with every `--fake-*` option, are checked to show no personal data, and are kept small (a handful per date). Validation evidence still stays outside the repository.
- Changes to this structure must be made in this section first. Other documents follow it.

---

## 21. Development Conventions

These conventions apply to all code and documentation.

### 21.1 Naming

- **Directories:** lowercase kebab-case (`control-center`, `lock-screen`), as in §20.
- **QML files:** PascalCase, named after the type they declare (`ActionButton.qml`). One visual component per file. The entry point is the exception: it is `shell.qml`, as fixed by AGENTS §5.
- **Service files:** PascalCase with the `Service` suffix (`AudioService.qml`).
- **JavaScript files:** camelCase (`formatDuration.js`).
- **Shell scripts:** kebab-case with `.sh` (`check.sh`, `install.sh`).
- **Properties, functions and object ids:** camelCase. Ids name the role of the object (`root`, `label`), not its type.
- **Signals:** camelCase, named for the event (`clicked`, `valueChanged`).
- **Theme tokens:** camelCase semantic names from §1 (`surfaceElevated`, `textMuted`).
- **Configuration keys in JSON:** camelCase.
- **Translation keys:** lowercase, dot-separated by area (`bar.clock.label`).
- **Component names** must describe purpose, not appearance. Avoid prefixes that describe the project or the framework.

### 21.2 QML and JavaScript organisation

- Import order: Quickshell modules first, then Qt modules, then project imports.
- A module imports services and components only through their public interfaces (§3). It never imports another module's internal files.
- Project directories are imported with Quickshell's `qs` scheme, for example `import qs.services.config` or `import qs.core`. A directory can only be imported this way when every path segment is a valid QML identifier, so `core/`, `services/*` and `components/*` never contain hyphens.
- Quickshell only registers a `qs.<dir>` module for directories it finds by following imports from `shell.qml`. A file loaded at runtime (a feature module or a development module) can therefore import only `qs` directories that `shell.qml` already imports, directly or through other imported files. Every `components/*` and `services/*` directory that modules use is imported in `shell.qml`.
- Feature modules are loaded by file URL through `core/ModuleLoader.qml`, never imported, so module directories may use kebab-case (`modules/control-center/`). Files inside a module refer to each other by relative path.
- Injected dependencies are declared with `required property`, for example `required property var theme`.
- Presentation stays in QML. Pure logic (no QML objects) goes to `.js` files, marked with `.pragma library` when it is stateless.
- Logic that needs unit tests (validation, merging, mapping) lives in a `.js` file next to its service, for example `services/config/configLogic.js`. It takes data as arguments and does no I/O. The QML service wires it to Quickshell. Unit tests cannot load Quickshell types, so this split is what makes services testable (`docs/validation/VALIDATION_STRATEGY.md` §3).
- Avoid global mutable state in JavaScript (AGENTS §6).
- Comments explain non-obvious decisions only (AGENTS, code comments rule).

### 21.3 Shell scripts

- Start with `#!/usr/bin/env bash` and `set -euo pipefail`.
- Pass arguments as arrays. Never interpolate user-controlled values into a command string (§9).
- Every script must pass `bash -n` and ShellCheck (AGENTS §17). `scripts/check.sh` runs both.

### 21.4 Git practice

- Commit messages start with `Add:`, `Fix:` or `Feat:` (AGENTS §19).
- Each commit is one logical change. Documentation and code for the same task may share a commit.
- Commit only when the user has authorized commits for the task (AGENTS §26).
- Never commit validation evidence, logs, screenshots or local configuration. `.gitignore` covers these.
- Branches:
  - `main` holds releases only. Every commit on `main` is a released version.
  - `develop` is the integration branch, and all day-to-day work is committed there.
  - A release merges `develop` into `main` and tags the merge commit.
  - Feature branches are optional and branch from `develop`.
- Release tags use `vMAJOR.MINOR.PATCH`, for example `v0.1.0`, following SemVer (`COMPONENT_SPECS.md` §41). A release is made only when the user decides the state is worth releasing.
- Versions before `1.0.0` (user decision, 2026-12-01):
  - A completed ROADMAP phase raises the minor version. `v0.1.0` is Phases 0 and 1; Phase 2 gives `0.2.0`, and so on up to Phase 6.
  - Fixes released between phases raise the patch version (`0.1.1`).
  - `1.0.0` is the first stable release after Phase 7 (`COMPONENT_SPECS.md` §41).
- Release steps:
  1. On `develop`, set `VERSION` and turn the changelog's `Unreleased` section into `X.Y.Z — YYYY-MM-DD`. Commit as `Add: release X.Y.Z`.
  2. Merge `develop` into `main` with `--no-ff`.
  3. Tag the merge commit with an annotated tag `vX.Y.Z`.
  4. Push `main` and the tag.
  5. Continue on `develop`.
- After `v1.0.0`, bugs are tracked as GitHub issues:
  - Each fix starts from an issue and is developed on a `fix/<issue-number>-<short-name>` branch from `develop`.
  - Its commit references the issue, for example `Fix: notification timer ignores hover (#12)`.
  - Patch releases (`vX.Y.Z+1`) group fixes.
  - Until `v1.0.0`, bugs are tracked in `TASKS.md`.

### 21.5 Validation tooling

- Entry point: `scripts/check.sh` (static) and `scripts/check.sh --runtime` (static plus isolated runtime). `--only` runs some checks (`qmllint`, `shell`, `unit`, `integration` or one integration test by name); the full output is also written to a log (default `${TMPDIR:-/tmp}/mao-shell-check.log`) and the summary names the failed checks.
- QML and JavaScript: Qt 6 `qmllint` at `/usr/lib/qt6/bin/qmllint`, with warnings treated as failures. `/usr/bin/qmllint` is the Qt 5 tool and must not be used.
- Scripts: `bash -n` and ShellCheck.
- Runtime: `scripts/run-nested.sh`, a nested Hyprland isolated from the user's session.
- Procedures, logs and limitations: `docs/validation/VALIDATION_STRATEGY.md`.

### 21.6 Logging

- Use Qt logging only: one `LoggingCategory` per service, module or core file, used with `console.debug/info/warn/error(category, ...)`. No custom logging framework.
- Category names follow the layer, for example `mao.shell`, `mao.core.modules`, `mao.services.config`, `mao.modules.bar`. Every category sets `defaultLogLevel: LoggingCategory.Info`.
- Levels:
  - `debug`: internal detail for development.
  - `info`: lifecycle events (a service is ready, a module is active), logged once and not on every update.
  - `warn`: a recoverable failure or degraded state.
  - `error`: a failure that disables a feature.
- **Development mode** is how `scripts/run-nested.sh` launches the shell: `--log-rules "mao.*.debug=true"` turns on debug output for every mao-shell category. **Production mode** is the default: `info` and above. There is no in-shell mode switch until a feature needs one.
- Never log credentials, tokens, clipboard contents, notification bodies or other personal data. Do not log inside frequently evaluated bindings.

---

## Final Principle

mao-shell must be built as a cohesive desktop shell, not as a collection of unrelated widgets.

Every module should follow the same architectural conventions, consume shared services, respect centralized configuration and theming, and remain independently maintainable.

Prefer explicit interfaces, predictable behavior, safe system integration, and simple implementations over unnecessary abstraction or complexity.

**Build a shell that is expressive in its design, disciplined in its architecture, and reliable in everyday use.**