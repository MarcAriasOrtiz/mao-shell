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

    // The palette this system's Wallust produced on 2026-11-30.
    readonly property var currentSystem: ({
            background: "#202121", foreground: "#E9E3D9",
            color0: "#464747", color1: "#4C473F", color2: "#524A44", color3: "#88475A",
            color4: "#7A6F5F", color5: "#627D6B", color6: "#90836F", color7: "#D7CEC1",
            color8: "#979087", color9: "#665F54", color10: "#6D635B", color11: "#B55F78",
            color12: "#A2947E", color13: "#82A78F", color14: "#C1AF93", color15: "#D7CEC1"
        })

    readonly property var tokenNames: ["spacing", "spacingSm", "spacingMd", "spacingLg", "spacingXl", "radius", "radiusSm", "radiusLg", "radiusPill", "focusRingWidth", "barThickness", "barThicknessTop", "barIndicatorThickness", "font", "fontMono", "textSize", "textSizeSm", "textSizeLg", "textSizeXl", "duration", "durationFast", "durationNormal", "durationSlow", "surfaceOpacity", "overlayOpacity", "disabledOpacity", "blurEnabled"]

    // --- colour maths ----------------------------------------------------------

    function test_categoryColours() {
        const colours = Logic.categoryColours(Logic.FALLBACK_PALETTE, 14);
        compare(colours.length, 14);
        compare(new Set(colours).size, 14);
        verify(colours.every(c => Logic.contrast(c, Logic.FALLBACK_PALETTE.background) >= 1.9), colours);
        // A palette of greys still gives as many.
        const grey = Object.assign({}, Logic.FALLBACK_PALETTE);
        for (let i = 0; i < 16; i++)
            grey[`color${i}`] = "#808080";
        compare(Logic.categoryColours(grey, 14).length, 14);
    }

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

    function test_mixAlpha() {
        compare(Logic.mixAlpha("#000000", "#FFFFFF", 0.5), "#808080");
        compare(Logic.mixAlpha("#00000000", "#FF000000", 0.5), "#80000000");
        compare(Logic.mixAlpha("#000000", "#00000000", 1), "#00000000");
    }

    function test_blendColors() {
        const to = { a: "#FFFFFF", b: "#80000000" };
        compare(Logic.blendColors(null, to, 0), to, "no previous colours: jump to target");
        compare(Logic.blendColors({ a: "#000000", b: "#00000000" }, to, 1), to);
        compare(Logic.blendColors({ a: "#000000" }, to, 0.5).a, "#808080");
    }

    // --- palette file ------------------------------------------------------------

    function test_parsePaletteText() {
        const text = JSON.stringify(Object.assign({ source: "wallust" }, currentSystem));
        const r = Logic.parsePaletteText(text);
        verify(r.ok);
        compare(r.palette.background, "#202121");
        verify(!Logic.parsePaletteText("{ nope").ok);
        verify(Logic.parsePaletteText("{ nope").error.startsWith("invalid JSON"));
        verify(!Logic.parsePaletteText('{"background": "#000000"}').ok);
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
        for (const palette of [Logic.FALLBACK_PALETTE, wallustSample, currentSystem]) {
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
        for (const palette of [Logic.FALLBACK_PALETTE, wallustSample, currentSystem]) {
            for (const hc of [false, true]) {
                const c = Logic.buildTokens(palette, { highContrast: hc }).colors;
                verify(Logic.contrast(c.text, c.surface) >= 4.5, `text contrast ${hc}`);
                verify(Logic.contrast(c.textMuted, c.surface) >= 4.5, `textMuted contrast ${hc}`);
            }
        }
    }

    function test_indicatorContrast() {
        for (const palette of [Logic.FALLBACK_PALETTE, wallustSample, currentSystem]) {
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

    function test_motionLevels() {
        const full = Logic.buildTokens(Logic.FALLBACK_PALETTE, {}).tokens;
        compare(full.motion, "full");
        verify(full.fadeDuration > 0 && full.elasticOvershoot > 0 && full.staggerDelay > 0);
        const reduced = Logic.buildTokens(Logic.FALLBACK_PALETTE, { reducedMotion: true }).tokens;
        compare(reduced.motion, "reduced");
        // Nothing moves; short fades remain.
        compare([reduced.durationNormal, reduced.elasticOvershoot, reduced.staggerDelay], [0, 0, 0]);
        verify(reduced.fadeDuration > 0 && reduced.fadeDuration < full.fadeDuration);
        for (const opts of [{ animations: false }, { animations: false, reducedMotion: true }]) {
            const off = Logic.buildTokens(Logic.FALLBACK_PALETTE, opts).tokens;
            compare(off.motion, "off");
            compare([off.durationFast, off.durationNormal, off.durationSlow, off.fadeDuration, off.elasticOvershoot, off.staggerDelay], [0, 0, 0, 0, 0, 0]);
        }
        compare(Logic.motionLevel({ animations: true }), "full");
        compare(Logic.motionLevel(undefined), "full");
    }

    function test_panelDuration() {
        const at = v => Logic.buildTokens(Logic.FALLBACK_PALETTE, { panelDuration: v }).tokens;
        compare([at(undefined).panelDuration, at(undefined).panelCloseDuration], [800, 296]);
        compare([at(1000).panelDuration, at(1000).panelCloseDuration], [1000, 370]);
        compare(at(50).panelDuration, 200);
        compare(at(9000).panelDuration, 2000);
        compare(at("slow").panelDuration, 800);
        const reduced = Logic.buildTokens(Logic.FALLBACK_PALETTE, { panelDuration: 1000, reducedMotion: true }).tokens;
        compare([reduced.panelDuration, reduced.panelCloseDuration], [0, 0]);
    }

    function test_paletteDuration() {
        compare(Logic.buildTokens(Logic.FALLBACK_PALETTE, {}).tokens.paletteDuration, 900);
        compare(Logic.buildTokens(Logic.FALLBACK_PALETTE, { reducedMotion: true }).tokens.paletteDuration, 120);
        compare(Logic.buildTokens(Logic.FALLBACK_PALETTE, { animations: false }).tokens.paletteDuration, 0);
    }

    function test_revealDurations() {
        const full = Logic.buildTokens(Logic.FALLBACK_PALETTE, {}).tokens;
        compare([full.revealDuration, full.revealStagger], [1100, 120]);
        const reduced = Logic.buildTokens(Logic.FALLBACK_PALETTE, { reducedMotion: true }).tokens;
        compare([reduced.revealDuration, reduced.revealStagger], [0, 0]);
    }

    function test_workspaceDuration() {
        const at = v => Logic.buildTokens(Logic.FALLBACK_PALETTE, { workspaceDuration: v }).tokens.workspaceDuration;
        compare([at(undefined), at(700), at(10), at(5000), at(null)], [450, 700, 100, 1500, 450]);
        compare(Logic.buildTokens(Logic.FALLBACK_PALETTE, { workspaceDuration: 700, animations: false }).tokens.workspaceDuration, 0);
    }

    function test_fonts() {
        const at = o => Logic.buildTokens(Logic.FALLBACK_PALETTE, o).tokens;
        const base = at({});
        compare([base.font, base.fontHeading, base.fontMono], ["sans-serif", "sans-serif", "monospace"]);
        compare([base.textSizeDisplay, base.headingWeight], [28, 600]);
        // Headings follow the interface font unless chosen.
        const inter = at({ fonts: { interface: " Inter ", headings: "", numbers: "JetBrains Mono" } });
        compare([inter.font, inter.fontHeading, inter.fontMono], ["Inter", "Inter", "JetBrains Mono"]);
        compare(at({ fonts: { interface: "Inter", headings: "Lora" } }).fontHeading, "Lora");
        // Not a string, empty, too long or control characters only: the default.
        const bad = at({ fonts: { interface: 12, headings: "x".repeat(200), numbers: "\u0001" } });
        compare([bad.font, bad.fontHeading, bad.fontMono], ["sans-serif", "sans-serif", "monospace"]);
        compare(at({ fonts: null }).font, "sans-serif");
        // The display size follows both scales.
        compare(at({ uiScale: 200, textScale: 150 }).textSizeDisplay, 84);
    }

    function test_scales() {
        const at = o => Logic.buildTokens(Logic.FALLBACK_PALETTE, o).tokens;
        const base = at({});
        compare([base.uiScale, base.textScale, base.textSize, base.iconSize, base.spacing], [1, 1, 13, 13, 8]);
        // Interface scale: every size, icons and text included.
        const big = at({ uiScale: 200 });
        compare([big.textSize, big.iconSize, big.spacing, big.radius, big.barThickness, big.barThicknessTop, big.focusRingWidth], [26, 26, 16, 20, 60, 76, 4]);
        // Text scale: letters only.
        const text = at({ textScale: 150 });
        compare([text.textSize, text.textSizeXl, text.iconSize, text.spacing, text.barThickness], [20, 30, 13, 8, 30]);
        // Both multiply; out of range or not a number is clamped or ignored.
        compare(at({ uiScale: 150, textScale: 150 }).textSize, 29);
        compare(at({ uiScale: 10, textScale: 900 }).textSize, Math.round(13 * 0.75 * 2));
        compare(at({ uiScale: "x", textScale: null }).textSize, 13);
        compare(at({ uiScale: 75 }).focusRingWidth, 2);
        // Density and scale combine.
        compare(at({ uiScale: 200, appearance: { density: "compact" } }).spacing, 12);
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
