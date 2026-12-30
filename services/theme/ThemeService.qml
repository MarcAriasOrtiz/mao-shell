pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.config
import "themeLogic.js" as Logic
import "appearanceLogic.js" as Appearance

// Single source of visual design tokens (DESIGN_PATTERNS.md §1).
//
// Colours come from a raw palette mapped to semantic roles. The raw palette is
// the JSON that Wallust writes through the mao-shell template
// ($XDG_CACHE_HOME/mao-shell/wallust.json); when it is missing or invalid, the
// documented fallback palette is used. Palette changes are animated.
// Accessibility settings (reduced motion, high contrast) are read from
// ConfigService and applied to the tokens immediately.
Singleton {
    id: root

    // "wallust" when the Wallust palette is in use, otherwise "fallback".
    readonly property string paletteSource: d.paletteSource

    // File written by the mao-shell Wallust template. MAO_SHELL_THEME_PALETTE
    // replaces it (development sessions, with a Wallust of their own).
    readonly property string palettePath: Quickshell.env("MAO_SHELL_THEME_PALETTE")
        || `${Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache"}/mao-shell/wallust.json`

    // "ready", or "degraded" when the Wallust file exists but is invalid (the
    // fallback palette is then in use). A missing file is not an error.
    readonly property string status: d.paletteError === "" ? "ready" : "degraded"
    readonly property string errorString: d.paletteError

    readonly property bool reducedMotion: ConfigService.values.accessibility?.reducedMotion ?? false
    // false turns every animation off (accessibility.animations, P5-001).
    readonly property bool animations: ConfigService.values.accessibility?.animations ?? true
    readonly property bool highContrast: ConfigService.values.accessibility?.highContrast ?? false

    // --- Colours ---------------------------------------------------------------
    readonly property color surface: d.shown.surface
    readonly property color surfaceElevated: d.shown.surfaceElevated
    readonly property color surfaceHovered: d.shown.surfaceHovered
    readonly property color primary: d.shown.primary
    readonly property color secondary: d.shown.secondary
    readonly property color accent: d.shown.accent
    readonly property color text: d.shown.text
    readonly property color textMuted: d.shown.textMuted
    readonly property color textDisabled: d.shown.textDisabled
    readonly property color border: d.shown.border
    readonly property color borderFocused: d.shown.borderFocused
    readonly property color success: d.shown.success
    readonly property color warning: d.shown.warning
    readonly property color error: d.shown.error
    readonly property color info: d.shown.info
    readonly property color overlay: d.shown.overlay
    readonly property color scrim: d.shown.scrim
    // Icons of the bars (Icon tone "bar"): the role chosen in Settings →
    // Icons (icons.barColor), the wallpaper's accent by default. In high
    // contrast they stay in the text colour.
    readonly property string barIconRole: ["accent", "primary", "secondary", "text"].includes(ConfigService.values.icons?.barColor) ? ConfigService.values.icons.barColor : "accent"
    readonly property color barIcon: root.highContrast ? root.text : root[root.barIconRole]

    // --- Spacing ----------------------------------------------------------------
    readonly property int spacingSm: d.built.tokens.spacingSm
    readonly property int spacing: d.built.tokens.spacing
    readonly property int spacingMd: d.built.tokens.spacingMd
    readonly property int spacingLg: d.built.tokens.spacingLg
    readonly property int spacingXl: d.built.tokens.spacingXl

    // --- Shape ------------------------------------------------------------------
    readonly property int radiusSm: d.built.tokens.radiusSm
    readonly property int radius: d.built.tokens.radius
    readonly property int radiusLg: d.built.tokens.radiusLg
    readonly property int radiusPill: d.built.tokens.radiusPill
    readonly property int focusRingWidth: d.built.tokens.focusRingWidth

    // Shell geometry
    readonly property int barThickness: d.built.tokens.barThickness
    readonly property int barThicknessTop: d.built.tokens.barThicknessTop
    readonly property int barIndicatorThickness: d.built.tokens.barIndicatorThickness

    // --- Typography -------------------------------------------------------------
    readonly property string font: d.built.tokens.font
    readonly property string fontMono: d.built.tokens.fontMono
    readonly property string fontHeading: d.built.tokens.fontHeading
    readonly property int headingWeight: d.built.tokens.headingWeight
    readonly property int textSizeSm: d.built.tokens.textSizeSm
    readonly property int textSize: d.built.tokens.textSize
    readonly property int textSizeLg: d.built.tokens.textSizeLg
    readonly property int textSizeXl: d.built.tokens.textSizeXl
    readonly property int textSizeDisplay: d.built.tokens.textSizeDisplay
    // Base of icon sizes: follows the interface scale, not the text scale.
    readonly property int iconSize: d.built.tokens.iconSize
    // Interface and text scales as factors (1 = 100 %), for the few fixed
    // sizes that are not tokens (P5-015).
    readonly property real uiScale: d.built.tokens.uiScale
    readonly property real textScale: d.built.tokens.textScale

    // --- Animation --------------------------------------------------------------
    // Durations are 0 with reduced motion; animations must use these tokens.
    readonly property int durationFast: d.built.tokens.durationFast
    readonly property int durationNormal: d.built.tokens.durationNormal
    readonly property int durationSlow: d.built.tokens.durationSlow
    readonly property int duration: d.built.tokens.duration
    readonly property int easing: Easing.OutCubic
    // Motion (P5-001): "full", "reduced" (fades only, nothing moves) or "off".
    // Use the components in components/motion rather than these directly.
    readonly property string motion: d.built.tokens.motion
    readonly property bool moving: root.motion === "full"
    readonly property int fadeDuration: d.built.tokens.fadeDuration
    readonly property real elasticOvershoot: d.built.tokens.elasticOvershoot
    readonly property real spring: d.built.tokens.spring
    readonly property real damping: d.built.tokens.damping
    readonly property int staggerDelay: d.built.tokens.staggerDelay
    // Opening and closing of panels, dashboards and subpanels (P5-004,
    // Settings → Animations); 0 below the full level.
    readonly property int panelDuration: d.built.tokens.panelDuration
    readonly property int panelCloseDuration: d.built.tokens.panelCloseDuration
    // The workspaces widget's indicator moving (Settings → Animations).
    readonly property int workspaceDuration: d.built.tokens.workspaceDuration
    // A new wallpaper's colours coming in (see revealPalette).
    readonly property int revealDuration: d.built.tokens.revealDuration
    readonly property int revealStagger: d.built.tokens.revealStagger
    readonly property int paletteDuration: d.built.tokens.paletteDuration
    readonly property int easingElastic: Easing.OutBack
    readonly property int easingExit: Easing.InCubic

    // --- Opacity and effects ------------------------------------------------------
    readonly property real surfaceOpacity: d.built.tokens.surfaceOpacity
    readonly property real overlayOpacity: d.built.tokens.overlayOpacity
    readonly property real disabledOpacity: d.built.tokens.disabledOpacity
    readonly property bool blurEnabled: d.built.tokens.blurEnabled

    // --- Visual profile (P5-013) ---------------------------------------------------
    // The profile chosen (appearanceLogic.PROFILE_IDS) and the values in
    // effect { opacity, blur, cards, density, motion }; the tokens above
    // follow them. Changed through SettingsService (appearance.*).
    readonly property string profile: Appearance.profileOf(ConfigService.values.appearance)
    readonly property var appearance: Appearance.effective(ConfigService.values.appearance)
    // The dashboard's tile cards: "filled" or "transparent".
    readonly property string cards: root.appearance.cards

    // Shows a Wallust palette now, ahead of the palette file (the wallpaper
    // selector uses the one it made beforehand for the image just applied;
    // the file, rewritten by Wallust a moment later, has the same colours).
    // Returns false when `raw` is not a valid palette.
    // Holding the colours (P5-005, user request 2026-12-06): while held, a new
    // palette is taken but the colours on screen stay as they are; when the
    // hold is released they blend to it. The wallpaper selector holds them
    // until it has gone, so the bars come back as they were and then change.
    // A hold is released by itself after 5 s.
    readonly property bool colorsHeld: d.held

    // The new colours come in with the bars (P5-005, user request
    // 2026-12-07), at the full motion level; otherwise they blend as above.
    // reveal goes through:
    //   "away"      the bars are gone (under the selector), colours held;
    //   "entering"  released: each bar slides back in with the old colours
    //               (revealDuration, revealStagger between bars);
    //   "swapping"  the frames take a picture of the old colours;
    //   "sweeping"  the new colours are on and the frames wipe the picture
    //               away over paletteDuration;
    //   ""          done.
    readonly property string reveal: d.reveal

    function holdColors() {
        d.held = true;
        holdLimit.restart();
    }

    // Holds the colours and sends the bars away until releaseColors().
    function revealPalette() {
        root.holdColors();
        if (root.moving)
            d.setReveal("away");
    }

    function releaseColors() {
        holdLimit.stop();
        if (!d.held)
            return;
        if (d.reveal === "away") {
            d.setReveal("entering");
            revealStep.interval = root.revealDuration + 3 * root.revealStagger;
            revealStep.restart();
            return;
        }
        d.held = false;
        transition.restart();
    }

    // Moves the reveal on to its next stage.
    Timer {
        id: revealStep

        onTriggered: {
            if (d.reveal === "entering") {
                d.setReveal("swapping");
                // Long enough for the frames to draw the old colours once
                // into their picture.
                revealStep.interval = 80;
                revealStep.restart();
            } else if (d.reveal === "swapping") {
                // The new colours at once: the frames sweep them in.
                d.held = false;
                transition.stop();
                d.progress = 1;
                d.setReveal("sweeping");
                revealStep.interval = d.built.tokens.paletteDuration;
                revealStep.restart();
            } else {
                d.setReveal("");
            }
        }
    }

    Timer {
        id: holdLimit

        interval: 5000
        onTriggered: root.releaseColors()
    }

    function adoptPalette(raw: var): bool {
        const r = Logic.validatePalette(raw);
        if (!r.ok) {
            console.warn(log, `adoptPalette: ${r.error}`);
            return false;
        }
        d.paletteError = "";
        d.usePalette(r.palette, "wallust");
        return true;
    }

    // Shows `raw` instead of the palette in use, without applying it
    // anywhere (P5-014, the palette chooser's preview); endPreview() returns
    // to the palette in use, which goes on following Wallust meanwhile.
    readonly property bool previewing: d.preview !== null
    // The raw palette applied (pinned or from the file), never a preview: for
    // what follows the palette outside the shell (Hyprland's borders, P5-030).
    // Colours of the palette for the parts of a chart (themeLogic.categoryColours).
    readonly property var categoryColors: Logic.categoryColours(root.appliedPalette, 14)
    readonly property var appliedPalette: d.pinned ?? d.rawPalette

    function previewPalette(raw: var): bool {
        const r = Logic.validatePalette(raw);
        if (!r.ok) {
            console.warn(log, `previewPalette: ${r.error}`);
            return false;
        }
        d.preview = r.palette;
        return true;
    }

    function endPreview() {
        d.preview = null;
    }

    // Keeps `raw` on screen while the palette file goes through other
    // palettes (applying a wallpaper with a chosen variant after the user's
    // palette script, P5-014); unpinPalette() returns to the file's palette.
    function pinPalette(raw: var): bool {
        const r = Logic.validatePalette(raw);
        if (!r.ok) {
            console.warn(log, `pinPalette: ${r.error}`);
            return false;
        }
        d.pinned = r.palette;
        return true;
    }

    function unpinPalette() {
        d.pinned = null;
    }

    QtObject {
        id: d

        property var rawPalette: Logic.FALLBACK_PALETTE
        property string paletteSource: "fallback"
        property string paletteError: ""
        property bool missingLogged: false
        property var preview: null
        property var pinned: null

        readonly property var built: Logic.buildTokens(d.preview ?? d.pinned ?? d.rawPalette, {
            reducedMotion: root.reducedMotion,
            animations: root.animations,
            highContrast: root.highContrast,
            panelDuration: ConfigService.values.animations?.panelDuration,
            workspaceDuration: ConfigService.values.animations?.workspaceDuration,
            appearance: root.appearance,
            uiScale: ConfigService.values.accessibility?.uiScale,
            textScale: ConfigService.values.accessibility?.textScale,
            fonts: ConfigService.values.fonts
        })

        // Colour transition: shown = blend(from, built.colors, progress).
        property var from: null
        property real progress: 1
        readonly property var shown: Logic.blendColors(d.from, d.built.colors, d.progress)

        property bool held: false
        property string reveal: ""

        function setReveal(stage) {
            console.debug(log, `reveal: ${stage || "done"}`);
            d.reveal = stage;
        }

        onBuiltChanged: {
            console.debug(log, `tokens rebuilt (palette: ${d.paletteSource}, motion: ${d.built.tokens.motion}, highContrast: ${root.highContrast})`);
            // Start the transition from what is on screen now; while the
            // colours are held, stay there until they are released.
            d.from = d.shown;
            transition.stop();
            d.progress = 0;
            if (!d.held)
                transition.restart();
        }

        function usePalette(palette, source) {
            if (source !== d.paletteSource)
                console.info(log, `palette source: ${source}`);
            d.paletteSource = source;
            d.rawPalette = palette;
        }

        function loadPalette(text) {
            const r = Logic.parsePaletteText(text);
            if (!r.ok) {
                d.paletteError = `Wallust palette ${root.palettePath}: ${r.error}`;
                console.warn(log, `${d.paletteError}; using fallback palette`);
                d.usePalette(Logic.FALLBACK_PALETTE, "fallback");
                return;
            }
            d.paletteError = "";
            d.usePalette(r.palette, "wallust");
        }
    }

    NumberAnimation {
        id: transition

        target: d
        property: "progress"
        from: 0
        to: 1
        duration: d.built.tokens.paletteDuration
        easing.type: Easing.InOutQuad
    }

    FileView {
        id: paletteFile

        path: root.palettePath
        watchChanges: true
        printErrors: false
        onLoaded: d.loadPalette(text())
        onFileChanged: reload()
        onLoadFailed: err => {
            if (err === FileViewError.FileNotFound) {
                // Logged once per change to the fallback, not on every reload.
                if (d.paletteSource !== "fallback" || d.paletteError !== "" || !d.missingLogged)
                    console.info(log, `no Wallust palette at ${root.palettePath}; using fallback palette`);
                d.missingLogged = true;
                d.paletteError = "";
            } else {
                d.paletteError = `Wallust palette ${root.palettePath}: ${FileViewError.toString(err)}`;
                console.warn(log, `${d.paletteError}; using fallback palette`);
            }
            d.usePalette(Logic.FALLBACK_PALETTE, "fallback");
        }
    }

    // A file can only be watched while its directory exists. Wallust creates
    // the directory on its first run, so create it now (it lives in the user's
    // cache directory) and re-arm the watch afterwards.
    Process {
        id: ensureDir

        command: ["mkdir", "-p", root.palettePath.substring(0, root.palettePath.lastIndexOf("/"))]
        onExited: (code, _status) => {
            if (code !== 0)
                console.warn(log, `could not create palette directory (exit ${code}); palette changes need a reload`);
            paletteFile.watchChanges = false;
            paletteFile.watchChanges = true;
            paletteFile.reload();
        }
    }

    LoggingCategory {
        id: log
        name: "mao.services.theme"
        defaultLogLevel: LoggingCategory.Info
    }

    Component.onCompleted: ensureDir.running = true

    // Command-line access for diagnostics and tests:
    //   qs ipc call theme get accent
    IpcHandler {
        target: "theme"

        // Value of one token as currently shown, as a string ("" if the token
        // does not exist). Colours may be mid-transition; see targetColor().
        function get(name: string): string {
            if (!Object.prototype.hasOwnProperty.call(d.built.colors, name) && !Object.prototype.hasOwnProperty.call(d.built.tokens, name))
                return "";
            const value = root[name];
            return value === undefined ? "" : String(value);
        }

        function status(): string {
            return `${root.status} (palette: ${root.paletteSource})`;
        }

        // Target colour of a role, ignoring any running transition.
        function targetColor(name: string): string {
            return d.built.colors[name] ?? "";
        }

        // Holds or releases the colours on screen (as the wallpaper selector
        // does while it closes).
        function hold(): string {
            root.holdColors();
            return "ok";
        }

        function release(): string {
            root.releaseColors();
            return "ok";
        }

        // Sends the bars away as the wallpaper selector does when it applies
        // an image; release() brings them back.
        function reveal(): string {
            root.revealPalette();
            return "ok";
        }

        function revealStage(): string {
            return root.reveal;
        }
    }
}
