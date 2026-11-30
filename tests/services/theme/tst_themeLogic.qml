import QtQuick
import QtTest
import "../../../services/theme/themeLogic.js" as Logic

TestCase {
    name: "ThemeLogic"

    // A real Wallust dark16 output, used as a second palette.
    readonly property var wallustSample: ({
            background: "#01000B", foreground: "#F0ECED",
            color0: "#01000B", color1: "#6A3B50", color2: "#595566", color3: "#A8505A",
            color4: "#76658C", color5: "#878188", color6: "#9E9798", color7: "#E0DCDD",
            color8: "#9D9A9A", color9: "#8D4E6B", color10: "#777188", color11: "#E06B78",
            color12: "#9D87BA", color13: "#B4ACB5", color14: "#D3C9CB", color15: "#E0DCDD"
        })

    readonly property var tokenNames: ["spacing", "spacingSm", "spacingMd", "spacingLg", "spacingXl", "radius", "radiusSm", "radiusLg", "radiusPill", "font", "fontMono", "textSize", "textSizeSm", "textSizeLg", "textSizeXl", "duration", "durationFast", "durationNormal", "durationSlow", "surfaceOpacity", "overlayOpacity", "disabledOpacity", "blurEnabled"]

    // --- colour maths ----------------------------------------------------------

    function test_parseAndFormatHex() {
        compare(Logic.parseHex("#FF8000"), { r: 255, g: 128, b: 0 });
        compare(Logic.parseHex("red"), null);
        compare(Logic.toHex({ r: 255, g: 128, b: 0 }), "#FF8000");
    }

    function test_mix() {
        compare(Logic.mix("#000000", "#FFFFFF", 0), "#000000");
        compare(Logic.mix("#000000", "#FFFFFF", 1), "#FFFFFF");
        compare(Logic.mix("#000000", "#FFFFFF", 0.5), "#808080");
    }

    function test_withAlpha() {
        compare(Logic.withAlpha("#112233", 0.5), "#80112233");
    }

    function test_contrastRatio() {
        fuzzyCompare(Logic.contrast("#000000", "#FFFFFF"), 21, 0.01);
        fuzzyCompare(Logic.contrast("#777777", "#777777"), 1, 0.001);
    }

    function test_hue() {
        fuzzyCompare(Logic.hueSat("#FF0000").hue, 0, 0.5);
        fuzzyCompare(Logic.hueSat("#00FF00").hue, 120, 0.5);
        fuzzyCompare(Logic.hueSat("#0000FF").hue, 240, 0.5);
        compare(Logic.hueSat("#808080").sat, 0);
    }

    // --- palette validation ----------------------------------------------------

    function test_fallbackPaletteIsValid() {
        verify(Logic.validatePalette(Logic.FALLBACK_PALETTE).ok);
    }

    function test_validatePaletteRejections() {
        verify(!Logic.validatePalette(null).ok);
        verify(!Logic.validatePalette([]).ok);
        const missing = Object.assign({}, wallustSample);
        delete missing.color15;
        compare(Logic.validatePalette(missing).error, 'palette.color15 must be a "#RRGGBB" colour');
        const bad = Object.assign({}, wallustSample, { color3: "rgb(1,2,3)" });
        verify(!Logic.validatePalette(bad).ok);
    }

    function test_validatePaletteNormalisesCase() {
        const lower = Object.assign({}, wallustSample, { background: "#01000b" });
        compare(Logic.validatePalette(lower).palette.background, "#01000B");
    }

    // --- token completeness ----------------------------------------------------

    function test_everyColourRolePresentAndValid() {
        for (const palette of [Logic.FALLBACK_PALETTE, wallustSample]) {
            const r = Logic.buildTokens(palette, {});
            for (const role of Logic.COLOR_ROLES) {
                verify(typeof r.colors[role] === "string", `missing colour role ${role}`);
                verify(/^#([0-9A-F]{6}|[0-9A-F]{8})$/.test(r.colors[role]), `bad colour ${role}: ${r.colors[role]}`);
            }
        }
    }

    function test_everyNonColourTokenPresent() {
        const t = Logic.buildTokens(Logic.FALLBACK_PALETTE, {}).tokens;
        for (const name of tokenNames)
            verify(t[name] !== undefined, `missing token ${name}`);
        compare(t.duration, t.durationNormal);
    }

    // --- contrast across palettes ------------------------------------------------

    function test_textContrast() {
        for (const palette of [Logic.FALLBACK_PALETTE, wallustSample]) {
            for (const hc of [false, true]) {
                const c = Logic.buildTokens(palette, { highContrast: hc }).colors;
                verify(Logic.contrast(c.text, c.surface) >= 4.5, `text contrast ${hc}`);
                verify(Logic.contrast(c.textMuted, c.surface) >= 4.5, `textMuted contrast ${hc}`);
            }
        }
    }

    function test_indicatorContrast() {
        for (const palette of [Logic.FALLBACK_PALETTE, wallustSample]) {
            const c = Logic.buildTokens(palette, {}).colors;
            for (const role of ["primary", "secondary", "accent", "success", "warning", "error", "info"])
                verify(Logic.contrast(c[role], c.surface) >= 3.0, `${role} contrast ${Logic.contrast(c[role], c.surface)}`);
        }
    }

    function test_statusHuesOnFallback() {
        const c = Logic.buildTokens(Logic.FALLBACK_PALETTE, {}).colors;
        const near = (hex, target, tol) => {
            const h = Logic.hueSat(hex).hue;
            return Math.min(Math.abs(h - target), 360 - Math.abs(h - target)) <= tol;
        };
        verify(near(c.success, 130, 35), "success is green-ish");
        verify(near(c.warning, 40, 35), "warning is amber-ish");
        verify(near(c.error, 355, 35), "error is red-ish");
        verify(near(c.info, 210, 40), "info is blue-ish");
    }

    // --- accessibility overrides -------------------------------------------------

    function test_reducedMotionZeroesDurations() {
        const t = Logic.buildTokens(Logic.FALLBACK_PALETTE, { reducedMotion: true }).tokens;
        compare(t.durationFast, 0);
        compare(t.durationNormal, 0);
        compare(t.durationSlow, 0);
        compare(t.duration, 0);
    }

    function test_highContrastOverrides() {
        const normal = Logic.buildTokens(Logic.FALLBACK_PALETTE, {});
        const hc = Logic.buildTokens(Logic.FALLBACK_PALETTE, { highContrast: true });
        compare(hc.colors.textMuted, hc.colors.text);
        compare(hc.colors.border, hc.colors.text);
        compare(hc.tokens.surfaceOpacity, 1.0);
        compare(hc.tokens.blurEnabled, false);
        verify(normal.colors.textMuted !== normal.colors.text);
    }

    function test_invalidPaletteFallsBack() {
        const r = Logic.buildTokens({ background: "nope" }, {});
        verify(r.paletteError.length > 0);
        compare(r.colors.surface, Logic.FALLBACK_PALETTE.background);
    }

    function test_baseTokensNotMutated() {
        Logic.buildTokens(Logic.FALLBACK_PALETTE, { reducedMotion: true });
        compare(Logic.buildTokens(Logic.FALLBACK_PALETTE, {}).tokens.durationNormal, 220);
    }
}
