pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.config
import "themeLogic.js" as Logic

// Single source of visual design tokens (DESIGN_PATTERNS.md §1).
//
// Colours come from a raw palette mapped to semantic roles. Until the Wallust
// integration exists, the raw palette is the documented fallback palette.
// Accessibility settings (reduced motion, high contrast) are read from
// ConfigService and applied to the tokens immediately.
Singleton {
    id: root

    // "fallback" until a Wallust palette is in use.
    readonly property string paletteSource: "fallback"

    // "ready" or "degraded" (palette invalid, fallback in use).
    readonly property string status: d.built.paletteError === "" ? "ready" : "degraded"
    readonly property string errorString: d.built.paletteError

    readonly property bool reducedMotion: ConfigService.values.accessibility?.reducedMotion ?? false
    readonly property bool highContrast: ConfigService.values.accessibility?.highContrast ?? false

    // --- Colours ---------------------------------------------------------------
    readonly property color surface: d.built.colors.surface
    readonly property color surfaceElevated: d.built.colors.surfaceElevated
    readonly property color surfaceHovered: d.built.colors.surfaceHovered
    readonly property color primary: d.built.colors.primary
    readonly property color secondary: d.built.colors.secondary
    readonly property color accent: d.built.colors.accent
    readonly property color text: d.built.colors.text
    readonly property color textMuted: d.built.colors.textMuted
    readonly property color textDisabled: d.built.colors.textDisabled
    readonly property color border: d.built.colors.border
    readonly property color borderFocused: d.built.colors.borderFocused
    readonly property color success: d.built.colors.success
    readonly property color warning: d.built.colors.warning
    readonly property color error: d.built.colors.error
    readonly property color info: d.built.colors.info
    readonly property color overlay: d.built.colors.overlay
    readonly property color scrim: d.built.colors.scrim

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

    // --- Typography -------------------------------------------------------------
    readonly property string font: d.built.tokens.font
    readonly property string fontMono: d.built.tokens.fontMono
    readonly property int textSizeSm: d.built.tokens.textSizeSm
    readonly property int textSize: d.built.tokens.textSize
    readonly property int textSizeLg: d.built.tokens.textSizeLg
    readonly property int textSizeXl: d.built.tokens.textSizeXl

    // --- Animation --------------------------------------------------------------
    // Durations are 0 with reduced motion; animations must use these tokens.
    readonly property int durationFast: d.built.tokens.durationFast
    readonly property int durationNormal: d.built.tokens.durationNormal
    readonly property int durationSlow: d.built.tokens.durationSlow
    readonly property int duration: d.built.tokens.duration
    readonly property int easing: Easing.OutCubic

    // --- Opacity and effects ------------------------------------------------------
    readonly property real surfaceOpacity: d.built.tokens.surfaceOpacity
    readonly property real overlayOpacity: d.built.tokens.overlayOpacity
    readonly property real disabledOpacity: d.built.tokens.disabledOpacity
    readonly property bool blurEnabled: d.built.tokens.blurEnabled

    QtObject {
        id: d

        property var rawPalette: Logic.FALLBACK_PALETTE

        readonly property var built: Logic.buildTokens(d.rawPalette, {
            reducedMotion: root.reducedMotion,
            highContrast: root.highContrast
        })

        onBuiltChanged: console.debug(log, `tokens rebuilt (palette: ${root.paletteSource}, reducedMotion: ${root.reducedMotion}, highContrast: ${root.highContrast})`)
    }

    LoggingCategory {
        id: log
        name: "mao.services.theme"
        defaultLogLevel: LoggingCategory.Info
    }

    Component.onCompleted: console.info(log, `ready (palette: ${root.paletteSource})`)

    // Command-line access for diagnostics and tests:
    //   qs ipc call theme get accent
    IpcHandler {
        target: "theme"

        // Value of one token, as a string ("" if the token does not exist).
        function get(name: string): string {
            if (!Object.prototype.hasOwnProperty.call(d.built.colors, name) && !Object.prototype.hasOwnProperty.call(d.built.tokens, name))
                return "";
            const value = root[name];
            return value === undefined ? "" : String(value);
        }

        function status(): string {
            return `${root.status} (palette: ${root.paletteSource})`;
        }
    }
}
