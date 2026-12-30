.pragma library
.import "../weather/weatherLogic.js" as Weather
.import "../assistant/assistantLogic.js" as Assistant
.import "../notifications/dndLogic.js" as Dnd
.import "../notifications/notificationLogic.js" as Notifications
.import "barSettingsLogic.js" as BarSettings
.import "../hyprland/keyboardLogic.js" as Keyboard
.import "../hyprland/windowRuleLogic.js" as WindowRules
.import "../applications/actionLogic.js" as Actions
.import "../activity/activityLogic.js" as Activity
.import "../../components/icons/iconLogic.js" as Icons

// Settings catalogue of the settings window (COMPONENT_SPECS.md §34.2): its
// sections, their fields and how each value is checked before ConfigService
// saves it. Pure, so it can be unit tested.
//
// A field is { path, kind, block?, ... } (`block`: see blocks()):
//   kind "toggle": a boolean;
//   kind "choice": one of `options` (strings);
//   kind "number": an integer between `min` and `max`; with `presets`
//                  (values) it is chosen among them as segments; with
//                  `own`, -1 (`min`) is "Hyprland's own" (P5-030), or of
//                  the program named `ownText`: `ownBase` is then where minus
//                  and plus start and `low` the least value besides -1;
//   kind "text":   a string of at most `max` characters, checked by `check`
//                  ("coordinates", "path": absolute or "~/...", or none);
//   kind "time":   "HH:mm";
//   kind "apps":   a list of application names (Do Not Disturb exceptions);
//   kind "rules":  the notification rules by application,
//                  [{ app, urgency?, kind? }] (notificationLogic.js);
//   kind "icons":  icon names that keep the base icon (the icon editor);
//   kind "widgets": the widget list of the bar `edge` (barSettingsLogic.js,
//                  edited by the widget editor);
//   kind "palettes": the palette chooser (P5-014); palette.style changes
//                  through PaletteService only;
//   kind "keyboards": the keyboard layouts mao-shell applies (P5-029),
//                  [{ layout, variant }] (keyboardLogic.checkLayouts);
//   kind "windowRules": Hyprland window rules (P5-016), checked whole by
//                  windowRuleLogic.check;
//   kind "actions": the user's launcher actions (P5-019), checked whole by
//                  actionLogic.check;
//   kind "activities", "activityRules": the activity profiles and their
//                  rules (P5-018, activityLogic.checkProfiles/checkRules);
//   kind "displays": the monitors (P5-031), changed through MonitorService
//                  only, never saved here;
//   kind "hyprlandImport": the import from a Hyprland .lua file (P5-031,
//                  HyprlandImportService); `path` is not a setting;
//   kind "hyprlandAdvanced": every option of Hyprland (P5-031), changed
//                  through HyprlandOptionService; `path` is not a setting;
//   kind "bootTheme": the boot menu's look (P5-037), applied through
//                  BootThemeService only; `path` is not a setting;
//   kind "assistantKey": the key of the assistant (P6-001), kept by the secret
//                  service through AssistantService; `path` is not a setting;
//   any kind with `option`: a Hyprland option (P5-031), read and changed
//                  through HyprlandOptionService only (hyprlandOptionLogic
//                  shownValue and storedValue: `int`, `factor`), as is
//   kind "hyprlandAnimations": Hyprland's animations;
//   kind "statistics": read only, the usage statistics (P5-020,
//                  UsageService); `path` is not a setting;
//   kind "shortcuts": read only, the global shortcuts and the Hyprland binds
//                  (BindService); `path` is not a setting and nothing is saved.
// Its texts are the translation keys settings.field.<path>.label and
// .description; a choice's option texts are settings.option.<path>.<value>.
// ConfigService checks the type again; ranges and options are checked here.

const SECTIONS = [
    { id: "language", icon: "language", group: "general", fields: [
        { path: "language", kind: "choice", options: ["auto", "es", "en"] }
    ] },
    // Visual profile (P5-013): `appearance.profile` and the details are not
    // configuration paths: SettingsService turns them into the `appearance`
    // object (appearanceLogic.js); changing a detail switches to Custom.
    { id: "appearance", icon: "brightness", group: "general", fields: [
        { path: "appearance.profile", block: "profile", kind: "choice", options: ["minimal", "glass", "balanced", "compact", "custom"] },
        // Colours (P5-014): Wallust's variants and the user's own palettes.
        { path: "palette.style", block: "colours", kind: "palettes" },
        { path: "appearance.opacity", block: "details", kind: "number", min: 50, max: 100, step: 2, unit: "%", slider: true },
        { path: "appearance.blur", block: "details", kind: "toggle" },
        { path: "appearance.cards", block: "details", kind: "choice", options: ["filled", "transparent"] },
        { path: "appearance.density", block: "details", kind: "choice", options: ["comfortable", "compact"] },
        { path: "appearance.motion", block: "details", kind: "choice", options: ["full", "quick", "reduced"] },
        // Size (P5-015): not part of the profiles.
        // Fixed steps (user 2026-12-15: a slider changed too much too
        // abruptly); the theme still reads 75-200 % from the configuration.
        { path: "accessibility.uiScale", block: "size", kind: "number", min: 75, max: 200, unit: "%", presets: [75, 100, 120, 140] },
        { path: "accessibility.textScale", block: "size", kind: "number", min: 75, max: 200, unit: "%", presets: [75, 100, 120, 140] },
        // Fonts (P5-015): an installed family, "" for the system's default.
        { path: "fonts.interface", block: "fonts", kind: "font", max: 128 },
        { path: "fonts.headings", block: "fonts", kind: "font", max: 128 },
        { path: "fonts.numbers", block: "fonts", kind: "font", max: 128 }
    ] },
    { id: "activity", icon: "gamepad", group: "general", fields: [
        { path: "activity.profiles", block: "profiles", kind: "activities" },
        { path: "activity.rules", block: "rules", kind: "activityRules" }
    ] },
    { id: "accessibility", icon: "visibility", group: "general", fields: [
        { path: "accessibility.reducedMotion", kind: "toggle" },
        { path: "accessibility.highContrast", kind: "toggle" }
    ] },
    // Motion (P5-001, P5-002): numbers with `slider` show as sliders.
    { id: "animations", icon: "sparkles", group: "general", fields: [
        { path: "accessibility.animations", block: "panels", kind: "toggle" },
        { path: "animations.panelDuration", block: "panels", kind: "number", min: 200, max: 2000, step: 50, unit: "ms", slider: true },
        { path: "animations.workspaceDuration", block: "panels", kind: "number", min: 100, max: 1500, step: 50, unit: "ms", slider: true },
        // Hyprland's own (P5-031): windows and workspaces.
        { path: "hyprland.animations:enabled", option: "animations:enabled", block: "hyprland", kind: "toggle" },
        { path: "hyprland.animations", block: "hyprland", kind: "hyprlandAnimations" },
        { path: "bars.hover.swell", block: "barHover", kind: "number", min: 0, max: 100, slider: true },
        { path: "bars.hover.lift", block: "barHover", kind: "number", min: 0, max: 100, slider: true },
        { path: "bars.hover.zoom", block: "barHover", kind: "number", min: 0, max: 100, slider: true },
        { path: "bars.hover.width", block: "barHover", kind: "number", min: 50, max: 200, slider: true }
    ] },
    { id: "icons", icon: "shapes", group: "general", fields: [
        { path: "icons.custom", kind: "toggle" },
        { path: "icons.barColor", kind: "choice", options: ["accent", "primary", "secondary", "text"] },
        { path: "icons.base", kind: "icons" }
    ] },
    { id: "shortcuts", icon: "command", group: "general", fields: [
        { path: "shortcuts", kind: "shortcuts" }
    ] },
    { id: "system", icon: "battery", group: "general", fields: [
        { path: "power.alerts", block: "battery", kind: "toggle" },
        { path: "power.lowPercent", block: "battery", kind: "number", min: 5, max: 50 },
        { path: "power.criticalPercent", block: "battery", kind: "number", min: 1, max: 30 }
    ] },
    // Usage statistics (P5-020): the switch, and a read-only view of the
    // counts (`usage.statistics` is not a setting; nothing is saved).
    { id: "usage", icon: "chart", group: "general", fields: [
        { path: "usage.enabled", block: "collect", kind: "toggle" },
        { path: "usage.statistics", block: "statistics", kind: "statistics" }
    ] },
    { id: "bars", icon: "layout", group: "desktop", fields: [{ path: "layouts.profiles", block: "layouts", kind: "layouts" },
        { path: "bars.windowGap", block: "windows", kind: "number", min: 0, max: 60, step: 1, unit: "px", slider: true }].concat(BarSettings.flatMap(BarSettings.EDGES, edge => [
        { path: `bars.${edge}.visibility`, block: edge, kind: "choice", options: BarSettings.VISIBILITY },
        { path: `bars.${edge}.widgets`, block: edge, kind: "widgets", edge: edge }
    ])) },
    // Window look of Hyprland (P5-030, WindowLookService): -1 is Hyprland's own.
    { id: "windows", icon: "windows", group: "desktop", fields: [
        { path: "windows.gapsIn", block: "gaps", kind: "number", min: -1, max: 60, unit: "px", own: true },
        { path: "windows.gapsOut", block: "gaps", kind: "number", min: -1, max: 60, unit: "px", own: true },
        { path: "windows.borderSize", block: "border", kind: "number", min: -1, max: 20, unit: "px", own: true },
        { path: "windows.rounding", block: "border", kind: "number", min: -1, max: 40, unit: "px", own: true },
        { path: "windows.paletteBorders", block: "border", kind: "toggle" },
        { path: "windowRules.rules", block: "rules", kind: "windowRules" }
    ] },
    // Hyprland's own options (P5-031): `option` is its name.
    { id: "effects", icon: "layers", group: "desktop", fields: [
        { path: "hyprland.decoration:active_opacity", option: "decoration:active_opacity", block: "opacity", kind: "number", min: 10, max: 100, step: 5, unit: "%", slider: true, factor: 100 },
        { path: "hyprland.decoration:inactive_opacity", option: "decoration:inactive_opacity", block: "opacity", kind: "number", min: 10, max: 100, step: 5, unit: "%", slider: true, factor: 100 },
        { path: "hyprland.decoration:fullscreen_opacity", option: "decoration:fullscreen_opacity", block: "opacity", kind: "number", min: 10, max: 100, step: 5, unit: "%", slider: true, factor: 100 },
        { path: "hyprland.decoration:blur:enabled", option: "decoration:blur:enabled", block: "blur", kind: "toggle" },
        { path: "hyprland.decoration:blur:size", option: "decoration:blur:size", block: "blur", kind: "number", min: 1, max: 20, step: 1, unit: "px", slider: true },
        { path: "hyprland.decoration:blur:passes", option: "decoration:blur:passes", block: "blur", kind: "number", min: 1, max: 8, step: 1, unit: "×", slider: true },
        { path: "hyprland.decoration:blur:noise", option: "decoration:blur:noise", block: "blur", kind: "number", min: 0, max: 20, step: 1, unit: "%", slider: true, factor: 100 },
        { path: "hyprland.decoration:blur:contrast", option: "decoration:blur:contrast", block: "blur", kind: "number", min: 0, max: 200, step: 5, unit: "%", slider: true, factor: 100 },
        { path: "hyprland.decoration:blur:brightness", option: "decoration:blur:brightness", block: "blur", kind: "number", min: 0, max: 200, step: 5, unit: "%", slider: true, factor: 100 },
        { path: "hyprland.decoration:blur:vibrancy", option: "decoration:blur:vibrancy", block: "blur", kind: "number", min: 0, max: 100, step: 5, unit: "%", slider: true, factor: 100 },
        { path: "hyprland.decoration:blur:xray", option: "decoration:blur:xray", block: "blur", kind: "toggle" },
        { path: "hyprland.decoration:blur:special", option: "decoration:blur:special", block: "blur", kind: "toggle" },
        { path: "hyprland.decoration:blur:popups", option: "decoration:blur:popups", block: "blur", kind: "toggle" },
        { path: "hyprland.decoration:shadow:enabled", option: "decoration:shadow:enabled", block: "shadow", kind: "toggle" },
        { path: "hyprland.decoration:shadow:range", option: "decoration:shadow:range", block: "shadow", kind: "number", min: 0, max: 100, step: 2, unit: "px", slider: true },
        { path: "hyprland.decoration:shadow:render_power", option: "decoration:shadow:render_power", block: "shadow", kind: "number", min: 1, max: 4, presets: [1, 2, 3, 4] },
        { path: "hyprland.decoration:shadow:sharp", option: "decoration:shadow:sharp", block: "shadow", kind: "toggle" },
        { path: "hyprland.decoration:dim_inactive", option: "decoration:dim_inactive", block: "dim", kind: "toggle" },
        { path: "hyprland.decoration:dim_strength", option: "decoration:dim_strength", block: "dim", kind: "number", min: 0, max: 100, step: 5, unit: "%", slider: true, factor: 100 },
        { path: "hyprland.decoration:dim_special", option: "decoration:dim_special", block: "dim", kind: "number", min: 0, max: 100, step: 5, unit: "%", slider: true, factor: 100 }
    ] },
    { id: "input", icon: "mouse", group: "desktop", fields: [
        { path: "hyprland.input:sensitivity", option: "input:sensitivity", block: "pointer", kind: "number", min: -100, max: 100, step: 5, unit: "%", slider: true, factor: 100 },
        { path: "hyprland.input:accel_profile", option: "input:accel_profile", block: "pointer", kind: "choice", options: ["adaptive", "flat"] },
        { path: "hyprland.input:follow_mouse", option: "input:follow_mouse", block: "pointer", kind: "choice", options: ["0", "1", "2", "3"], int: true },
        { path: "hyprland.input:natural_scroll", option: "input:natural_scroll", block: "pointer", kind: "toggle" },
        { path: "hyprland.input:scroll_factor", option: "input:scroll_factor", block: "pointer", kind: "number", min: 10, max: 500, step: 10, unit: "%", slider: true, factor: 100 },
        { path: "hyprland.input:left_handed", option: "input:left_handed", block: "pointer", kind: "toggle" },
        { path: "hyprland.input:touchpad:tap-to-click", option: "input:touchpad:tap-to-click", block: "touchpad", kind: "toggle" },
        { path: "hyprland.input:touchpad:tap-and-drag", option: "input:touchpad:tap-and-drag", block: "touchpad", kind: "toggle" },
        { path: "hyprland.input:touchpad:natural_scroll", option: "input:touchpad:natural_scroll", block: "touchpad", kind: "toggle" },
        { path: "hyprland.input:touchpad:scroll_factor", option: "input:touchpad:scroll_factor", block: "touchpad", kind: "number", min: 10, max: 500, step: 10, unit: "%", slider: true, factor: 100 },
        { path: "hyprland.input:touchpad:disable_while_typing", option: "input:touchpad:disable_while_typing", block: "touchpad", kind: "toggle" },
        { path: "hyprland.input:touchpad:clickfinger_behavior", option: "input:touchpad:clickfinger_behavior", block: "touchpad", kind: "toggle" },
        { path: "hyprland.input:repeat_delay", option: "input:repeat_delay", block: "typing", kind: "number", min: 100, max: 1500, step: 50, unit: "ms", slider: true },
        { path: "hyprland.input:repeat_rate", option: "input:repeat_rate", block: "typing", kind: "number", min: 1, max: 100, step: 1, unit: "/s", slider: true },
        { path: "hyprland.input:numlock_by_default", option: "input:numlock_by_default", block: "typing", kind: "toggle" }
    ] },
    // The monitors (P5-031, MonitorService).
    { id: "displays", icon: "monitor", group: "desktop", fields: [
        { path: "displays.monitors", kind: "displays" }
    ] },
    // Every other option of Hyprland (P5-031).
    { id: "hyprlandAdvanced", icon: "settings", group: "desktop", fields: [
        { path: "hyprlandAdvanced", kind: "hyprlandAdvanced" }
    ] },
    // Settings read from a Hyprland .lua file (P5-031, HyprlandImportService).
    { id: "hyprlandImport", icon: "file", group: "desktop", fields: [
        { path: "hyprlandImport", kind: "hyprlandImport" }
    ] },
    { id: "wallpaper", icon: "image", group: "desktop", fields: [
        { path: "wallpaper.directory", block: "images", kind: "text", max: 512, check: "path" },
        { path: "wallpaper.paletteScript", block: "images", kind: "text", max: 512, check: "path" },
        { path: "wallpaper.pathFile", block: "images", kind: "text", max: 512, check: "path" },
        { path: "wallpaper.engine.fps", block: "engine", kind: "number", min: 10, max: 60, step: 5, unit: "fps", slider: true },
        { path: "wallpaper.engine.mouse", block: "engine", kind: "toggle" },
        { path: "wallpaper.engine.parallax", block: "engine", kind: "toggle" },
        { path: "wallpaper.engine.directory", block: "engine", kind: "text", max: 512, check: "path" }
    ] },
    // The login screen (P5-036, LoginThemeService).
    { id: "login", icon: "lock", group: "desktop", fields: [
        { path: "login.video", kind: "toggle" }
    ] },
    // The boot menu (P5-037, BootThemeService).
    { id: "boot", icon: "reboot", group: "desktop", fields: [
        { path: "boot.theme", kind: "bootTheme" }
    ] },
    // The assistant (P6-001, AssistantService).
    { id: "assistant", icon: "assistant", group: "desktop", fields: [
        { path: "assistant.backend", block: "model", kind: "choice", options: ["deepseek", "ollama", "lmstudio", "custom"] },
        { path: "assistant.model", block: "model", kind: "text", max: 200 },
        { path: "assistant.thinking", block: "model", kind: "toggle" },
        { path: "assistant.url", block: "model", kind: "text", max: 300, check: "url" },
        { path: "assistant.key", block: "key", kind: "assistantKey" },
        { path: "assistant.character", block: "look", kind: "choice", options: ["oni", "robot", "droide", "none"] },
        { path: "assistant.colors", block: "look", kind: "choice", options: ["red", "pink", "green", "palette"] },
        { path: "assistant.keep", block: "history", kind: "toggle" }
    ] },
    // Mao-Term's look (P5-035, TerminalThemeService): -1 is its own.
    { id: "terminal", icon: "terminal", group: "desktop", fields: [
        { path: "terminal.follow", block: "look", kind: "toggle" },
        { path: "terminal.font", block: "text", kind: "font", max: 128 },
        { path: "terminal.fontSize", block: "text", kind: "number", min: -1, max: 40, unit: "pt", own: true, ownText: "Mao-Term", ownBase: 13, low: 6 },
        { path: "terminal.opacity", block: "window", kind: "number", min: -1, max: 100, unit: "%", own: true, ownText: "Mao-Term", ownBase: 100, low: 20 }
    ] },
    { id: "launcher", icon: "search", group: "desktop", fields: [
        { path: "launcher.position", block: "place", kind: "choice", options: ["center", "top", "bottom", "left", "right"] },
        { path: "launcher.align", block: "place", kind: "choice", options: ["start", "center", "end"] },
        { path: "launcher.textScale", block: "size", kind: "number", min: 70, max: 200, step: 5, unit: "%", slider: true },
        { path: "launcher.iconScale", block: "size", kind: "number", min: 70, max: 250, step: 5, unit: "%", slider: true },
        { path: "launcher.blur", block: "backdrop", kind: "toggle" },
        { path: "launcher.dim", block: "backdrop", kind: "number", min: 0, max: 95, step: 5, unit: "%", slider: true },
        { path: "launcher.actions", block: "actions", kind: "actions" }
    ] },
    { id: "powerMenu", icon: "power", group: "desktop", fields: [
        { path: "powerMenu.size", block: "size", kind: "number", min: 60, max: 220, step: 5, unit: "%", slider: true },
        { path: "powerMenu.blur", block: "backdrop", kind: "toggle" },
        { path: "powerMenu.dim", block: "backdrop", kind: "number", min: 0, max: 95, step: 5, unit: "%", slider: true }
    ] },
    { id: "notifications", icon: "bell", group: "desktop", fields: [
        { path: "notifications.popups", block: "popups", kind: "toggle" },
        { path: "notifications.maxCards", block: "popups", kind: "number", min: 1, max: 6 },
        { path: "notifications.dnd.scheduled", block: "dnd", kind: "toggle" },
        { path: "notifications.dnd.from", block: "dnd", kind: "time" },
        { path: "notifications.dnd.to", block: "dnd", kind: "time" },
        { path: "notifications.dnd.allowCritical", block: "dnd", kind: "toggle" },
        { path: "notifications.dnd.exceptions", block: "dnd", kind: "apps" },
        { path: "notifications.rules", block: "rules", kind: "rules" }
    ] },
    { id: "clipboard", icon: "clipboard", group: "desktop", fields: [
        { path: "clipboard.recording", kind: "toggle" },
        { path: "clipboard.maxItems", kind: "number", min: 10, max: 5000 }
    ] },
    { id: "screenshot", icon: "camera", group: "desktop", fields: [
        { path: "screenshot.directory", block: "capture", kind: "text", max: 512, check: "path" },
        { path: "screenshot.copy", block: "capture", kind: "toggle" },
        { path: "screenshotWidget.fullScreen", block: "widget", kind: "toggle" },
        { path: "screenshotWidget.delay", block: "widget", kind: "number", min: 0, max: 10, step: 1, unit: "s" }
    ] },
    // Options of bar widgets, shared by every widget of the type
    // (widgetRegistry `shared`; user decision 2026-12-07).
    { id: "clock", icon: "calendar", group: "widgets", fields: [
        { path: "clock.format", kind: "text", max: 32 }
    ] },
    { id: "weather", icon: "weather-partly", group: "widgets", fields: [
        { path: "weather.enabled", block: "show", kind: "toggle" },
        { path: "weather.withClock", block: "show", kind: "toggle" },
        { path: "weatherWidget.temperature", block: "show", kind: "toggle" },
        { path: "weather.units", block: "show", kind: "choice", options: ["celsius", "fahrenheit"] },
        { path: "weather.autoLocate", block: "location", kind: "toggle" },
        { path: "weather.city", block: "location", kind: "text", max: 100 },
        { path: "weather.coordinates", block: "location", kind: "text", max: 40, check: "coordinates" }
    ] },
    { id: "timer", icon: "timer", group: "widgets", fields: [
        { path: "timer.defaultMinutes", kind: "number", min: 1, max: 1439, step: 1, unit: "min" },
        { path: "timer.withClock", kind: "toggle" },
        { path: "timer.sound", kind: "toggle" }
    ] },
    { id: "workspaces", icon: "dashboard", group: "widgets", fields: [
        { path: "workspaces.minimum", kind: "number", min: 0, max: 20, step: 1 },
        { path: "workspaces.scroll", kind: "toggle" }
    ] },
    { id: "openApps", icon: "app", group: "widgets", fields: [
        { path: "openApps.thisMonitor", kind: "toggle" },
        { path: "openApps.grouped", kind: "toggle" },
        { path: "openApps.middleClose", kind: "toggle" },
        { path: "openApps.iconSize", kind: "number", min: 40, max: 100, step: 5, unit: "%", slider: true }
    ] },
    { id: "favorites", icon: "star", group: "widgets", fields: [
        { path: "favorites.apps", kind: "favorites", max: 12 },
        { path: "favorites.icons", kind: "toggle" }
    ] },
    { id: "performance", icon: "gauge", group: "widgets", fields: [
        { path: "performance.cpu", kind: "toggle" },
        { path: "performance.memory", kind: "toggle" },
        { path: "performance.gpu", kind: "toggle" }
    ] },
    { id: "audio", icon: "volume", group: "widgets", fields: [
        { path: "audio.output", block: "show", kind: "toggle" },
        { path: "audio.input", block: "show", kind: "toggle" },
        { path: "audio.percent", block: "show", kind: "toggle" },
        { path: "audio.dial", block: "show", kind: "toggle" },
        { path: "audio.ring", block: "show", kind: "toggle" },
        { path: "audio.step", block: "control", kind: "number", min: 1, max: 20, step: 1, unit: "%" }
    ] },
    { id: "visualizer", icon: "music", group: "widgets", fields: [
        { path: "visualizer.enabled", block: "look", kind: "toggle" },
        { path: "visualizer.style", block: "look", kind: "choice", options: ["wave", "ripple", "bars"] },
        { path: "visualizer.sides", block: "look", kind: "choice", options: ["both", "left", "right"] },
        { path: "visualizer.height", block: "look", kind: "number", min: 4, max: 60, step: 1, unit: "px", slider: true },
        { path: "visualizer.lower", block: "look", kind: "number", min: 0, max: 90, step: 5, unit: "%", slider: true },
        { path: "visualizer.gradient", block: "look", kind: "toggle" },
        { path: "visualizer.boost", block: "response", kind: "toggle" },
        { path: "visualizer.sensitivity", block: "response", kind: "number", min: 10, max: 300, step: 10, unit: "%", slider: true },
        { path: "visualizer.smoothing", block: "response", kind: "number", min: 0, max: 100, step: 5, slider: true }
    ] },
    { id: "network", icon: "wifi", group: "widgets", fields: [
        { path: "networkWidget.vpn", kind: "toggle" }
    ] },
    { id: "bluetooth", icon: "bluetooth", group: "widgets", fields: [
        { path: "bluetooth.count", kind: "toggle" }
    ] },
    { id: "keyboard", icon: "keyboard", group: "widgets", fields: [
        { path: "keyboard.layouts", block: "layouts", kind: "keyboards" },
        { path: "keyboard.icon", block: "widget", kind: "toggle" }
    ] }
];

// A section's fields in blocks, each shown as one card under its title
// (settings.block.<section>.<block>): consecutive fields with the same
// `block`; fields without one form a block without a title.
function blocks(section) {
    const out = [];
    for (const f of section?.fields ?? []) {
        const id = f.block ?? "";
        if (out.length === 0 || out[out.length - 1].id !== id)
            out.push({ id: id, fields: [] });
        out[out.length - 1].fields.push(f);
    }
    return out;
}

function sectionIds() {
    return SECTIONS.map(s => s.id);
}

function section(id) {
    return SECTIONS.find(s => s.id === id) ?? null;
}

function field(path) {
    for (const s of SECTIONS) {
        const f = s.fields.find(x => x.path === path);
        if (f)
            return f;
    }
    return null;
}

// The section of a bar widget type's options: its shared group's first
// field ("bars" for a type without one).
const WIDGET_SECTIONS = { clock: "clock", workspaces: "workspaces", performance: "performance", audio: "audio",
    network: "network", bluetooth: "bluetooth", weather: "weather", screenshot: "screenshot",
    "keyboard-layout": "keyboard", "open-apps": "openApps", "app-menu": "favorites", timer: "timer" };

function sectionForWidget(type) {
    return WIDGET_SECTIONS[type] ?? "bars";
}

function sectionOf(path) {
    return SECTIONS.find(s => s.fields.some(f => f.path === path))?.id ?? "";
}

// A list as a plain array: values that went through a typed QML function
// argument arrive as list objects without Array.isArray. null otherwise.
function list(value) {
    if (Array.isArray(value))
        return value;
    return value !== null && typeof value === "object" && typeof value.length === "number" ? Array.from(value) : null;
}

// Checks a new value of the field at `path`, given the current settings
// `values`. Returns { value, error }: the value to save (text trimmed, a
// number rounded) and "" — or a translation key (settings.error.*) with the
// value unchanged.
function validate(path, value, values) {
    const f = field(path);
    if (f === null)
        return { value: value, error: "settings.error.unknown" };
    if (f.option !== undefined || f.kind === "hyprlandAnimations")
        return { value: value, error: "settings.error.readOnly" };
    // A list passed through a QML signal's `var` parameter arrives as a
    // V4Sequence (not an Array, nor are the lists inside it): a JSON copy
    // gives plain arrays and objects to the checks below.
    if (value !== null && typeof value === "object" && !Array.isArray(value) && typeof value.length === "number")
        value = JSON.parse(JSON.stringify(value));
    if (f.kind === "toggle")
        return typeof value === "boolean" ? { value: value, error: "" } : { value: value, error: "settings.error.type" };
    if (f.kind === "choice")
        return f.options.includes(value) ? { value: value, error: "" } : { value: value, error: "settings.error.option" };
    if (f.kind === "number") {
        const n = typeof value === "string" && value.trim() !== "" ? Number(value) : value;
        if (typeof n !== "number" || !isFinite(n))
            return { value: value, error: "settings.error.number" };
        const rounded = Math.round(n);
        if (rounded < f.min || rounded > f.max || f.low !== undefined && rounded !== f.min && rounded < f.low)
            return { value: value, error: "settings.error.range" };
        if (path === "power.criticalPercent" && rounded >= Number(values?.power?.lowPercent ?? 15))
            return { value: value, error: "settings.error.criticalAboveLow" };
        if (path === "power.lowPercent" && rounded <= Number(values?.power?.criticalPercent ?? 5))
            return { value: value, error: "settings.error.lowBelowCritical" };
        return { value: rounded, error: "" };
    }
    if (f.kind === "text") {
        if (typeof value !== "string")
            return { value: value, error: "settings.error.type" };
        // eslint-disable-next-line no-control-regex
        const text = value.replace(/[\u0000-\u001f\u007f]+/g, " ").replace(/\s+/g, " ").trim();
        if (text.length > f.max)
            return { value: value, error: "settings.error.tooLong" };
        // A folder or file: absolute, or below the home directory ("~/...").
        if (f.check === "path" && text !== "" && !/^(\/|~\/|~$)/.test(text))
            return { value: value, error: "settings.error.path" };
        if (f.check === "coordinates" && text !== "" && Weather.parseCoordinates(text) === null)
            return { value: value, error: "settings.error.coordinates" };
        if (f.check === "url" && text !== "" && Assistant.cleanUrl(text) === "")
            return { value: value, error: "settings.error.url" };
        return { value: text, error: "" };
    }
    // A font family name; whether it is installed is the picker's concern
    // (a missing one is replaced by Qt with a similar font).
    if (f.kind === "font") {
        if (typeof value !== "string")
            return { value: value, error: "settings.error.type" };
        // eslint-disable-next-line no-control-regex
        const name = value.replace(/[\u0000-\u001f\u007f]+/g, "").trim();
        return name.length > f.max ? { value: value, error: "settings.error.tooLong" } : { value: name, error: "" };
    }
    if (f.kind === "time")
        return typeof value === "string" && Dnd.minutes(value.trim()) !== null ? { value: value.trim(), error: "" } : { value: value, error: "settings.error.time" };
    if (f.kind === "apps") {
        const items = list(value);
        if (items === null || items.length > 100)
            return { value: value, error: "settings.error.type" };
        const apps = [];
        for (const item of items) {
            const app = typeof item === "string" ? Notifications.text(item, Notifications.MAX_APP, false) : "";
            if (app === "")
                return { value: value, error: "settings.error.app" };
            if (!apps.includes(app))
                apps.push(app);
        }
        return { value: apps, error: "" };
    }
    // Desktop entry ids, in order, without repeats.
    if (f.kind === "favorites") {
        const items = list(value);
        if (items === null || !items.every(id => typeof id === "string" && id.trim() !== "" && id.length <= 200))
            return { value: value, error: "settings.error.type" };
        const ids = Array.from(new Set(items.map(id => id.trim())));
        return ids.length > f.max ? { value: value, error: "settings.error.tooMany" } : { value: ids, error: "" };
    }
    if (f.kind === "icons") {
        const items = list(value);
        if (items === null || items.length > 500)
            return { value: value, error: "settings.error.type" };
        if (!items.every(n => typeof n === "string" && /^[a-z][a-z0-9-]{0,63}$/.test(n)))
            return { value: value, error: "settings.error.icon" };
        return { value: Array.from(new Set(items)), error: "" };
    }
    // Layout profiles change through LayoutService only (P4-021).
    if (f.kind === "shortcuts" || f.kind === "layouts" || f.kind === "palettes" || f.kind === "statistics" || f.kind === "displays" || f.kind === "hyprlandImport" || f.kind === "hyprlandAdvanced" || f.kind === "bootTheme" || f.kind === "assistantKey")
        return { value: value, error: "settings.error.readOnly" };
    if (f.kind === "keyboards")
        return Keyboard.checkLayouts(value);
    if (f.kind === "windowRules")
        return WindowRules.check(value);
    if (f.kind === "actions")
        return Actions.check(value);
    if (f.kind === "activities")
        return Activity.checkProfiles(value, Icons.NAMES);
    if (f.kind === "activityRules")
        return Activity.checkRules(value);
    if (f.kind === "widgets")
        return BarSettings.check(values?.bars, f.edge, value);
    if (f.kind === "rules") {
        const items = list(value);
        if (items === null || items.length > Notifications.MAX_RULES)
            return { value: value, error: "settings.error.type" };
        let rules = [];
        for (const r of items) {
            if (r === null || typeof r !== "object" || typeof r.app !== "string")
                return { value: value, error: "settings.error.rule" };
            const next = Notifications.withRule(rules, r.app, r.urgency ?? "", r.kind ?? "");
            if (next === null)
                return { value: value, error: "settings.error.rule" };
            rules = next;
        }
        return { value: rules, error: "" };
    }
    return { value: value, error: "settings.error.unknown" };
}

// Applications to offer in the notification settings: those seen in the
// history and those already in the exceptions or rules, once each, by name.
function knownApps(historyApps, exceptions, rules) {
    const names = [].concat(historyApps ?? [], exceptions ?? [], (rules ?? []).map(r => r?.app))
        .filter(a => typeof a === "string" && a.trim() !== "");
    return Array.from(new Set(names)).sort((a, b) => a.localeCompare(b));
}

// The rule of an application: { urgency, kind }, "" for what it says itself.
function ruleOf(rules, app) {
    const r = Notifications.rule(rules, app);
    return { urgency: r?.urgency ?? "", kind: r?.kind ?? "" };
}

// Lower case without accents, for comparison.
function normalize(text) {
    return String(text ?? "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();
}

// Searches translated entries [{ section, path, label, description, sectionTitle, keywords }]
// (path "" for a whole section; keywords: the option texts): every word of
// `query` must appear in the label, the description, the section title or the
// keywords. Labels that start with the
// query come first; order is kept otherwise. At most `max` results.
function search(entries, query, max) {
    const words = normalize(query).split(/\s+/).filter(w => w !== "");
    if (words.length === 0)
        return [];
    const scored = [];
    entries.forEach((e, i) => {
        const label = normalize(e.label);
        const all = `${label} ${normalize(e.description)} ${normalize(e.sectionTitle)} ${normalize(e.keywords)}`;
        if (!words.every(w => all.includes(w)))
            return;
        scored.push({ entry: e, rank: label.startsWith(words.join(" ")) ? 0 : words.every(w => label.includes(w)) ? 1 : 2, i: i });
    });
    scored.sort((a, b) => a.rank - b.rank || a.i - b.i);
    return scored.slice(0, max ?? 8).map(s => s.entry);
}
