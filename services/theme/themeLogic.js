.pragma library

// Pure theme logic for ThemeService: colour maths, the fallback palette, the
// mapping from a raw Wallust-shaped palette to semantic colour roles, and the
// non-colour design tokens. No I/O.
//
// A raw palette has Wallust's shape: { background, foreground, color0..color15 }
// with "#RRGGBB" strings. The same mapping is used for the fallback palette and
// for Wallust output, so every colour the UI sees comes from a raw palette.

// --- Fallback palette ------------------------------------------------------------
//
// Used when no Wallust palette is available. This is the only place in the
// project where literal colours are allowed (COMPONENT_SPECS.md §8.2). It is a
// dark palette with the same structure as Wallust's dark16 scheme: color0-7
// base colours, color8-15 their brighter variants.
const FALLBACK_PALETTE = {
    background: "#16161C",
    foreground: "#E6E1DC",
    color0: "#16161C",
    color1: "#7A3E48",
    color2: "#4E6B57",
    color3: "#8A6A3E",
    color4: "#4F5F86",
    color5: "#6E5283",
    color6: "#4A7378",
    color7: "#C9C3BC",
    color8: "#6C6A72",
    color9: "#C2616F",
    color10: "#79A587",
    color11: "#D3A55F",
    color12: "#7F93C7",
    color13: "#A587C2",
    color14: "#72AAB0",
    color15: "#E6E1DC"
};

const PALETTE_KEYS = ["background", "foreground"].concat(Array.from({ length: 16 }, (_, i) => `color${i}`));

// Semantic colour roles every theme must provide (DESIGN_PATTERNS.md §1).
const COLOR_ROLES = ["surface", "surfaceElevated", "surfaceHovered", "primary", "secondary", "accent", "text", "textMuted", "textDisabled", "border", "borderFocused", "success", "warning", "error", "info", "overlay", "scrim"];

// --- Colour maths ----------------------------------------------------------------

function parseHex(hex) {
    const m = /^#([0-9a-fA-F]{6})$/.exec(hex);
    if (m === null)
        return null;
    const n = parseInt(m[1], 16);
    return { r: (n >> 16) & 255, g: (n >> 8) & 255, b: n & 255 };
}

function toHex(rgb) {
    const c = v => Math.max(0, Math.min(255, Math.round(v))).toString(16).padStart(2, "0");
    return `#${c(rgb.r)}${c(rgb.g)}${c(rgb.b)}`.toUpperCase();
}

// Linear blend: t = 0 gives a, t = 1 gives b.
function mix(a, b, t) {
    const x = parseHex(a), y = parseHex(b);
    return toHex({ r: x.r + (y.r - x.r) * t, g: x.g + (y.g - x.g) * t, b: x.b + (y.b - x.b) * t });
}

// Like mix(), but also accepts "#AARRGGBB" and blends the alpha channel. The
// result keeps the 8-digit form when either input has one.
function mixAlpha(a, b, t) {
    const split = hex => hex.length === 9 ? { alpha: parseInt(hex.slice(1, 3), 16) / 255, rgb: `#${hex.slice(3)}` } : { alpha: 1, rgb: hex };
    const x = split(a), y = split(b);
    const rgb = mix(x.rgb, y.rgb, t);
    if (a.length !== 9 && b.length !== 9)
        return rgb;
    return withAlpha(rgb, x.alpha + (y.alpha - x.alpha) * t);
}

// Blends two colour-role objects (used for palette transitions).
function blendColors(from, to, t) {
    const out = {};
    for (const role of Object.keys(to))
        out[role] = from && from[role] !== undefined ? mixAlpha(from[role], to[role], t) : to[role];
    return out;
}

// "#RRGGBB" plus alpha (0-1) as "#AARRGGBB", the form QML colour strings accept.
function withAlpha(hex, alpha) {
    const a = Math.max(0, Math.min(255, Math.round(alpha * 255))).toString(16).padStart(2, "0");
    return `#${a.toUpperCase()}${hex.slice(1)}`;
}

// WCAG relative luminance and contrast ratio.
function luminance(hex) {
    const { r, g, b } = parseHex(hex);
    const lin = v => {
        const s = v / 255;
        return s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4);
    };
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);
}

function contrast(a, b) {
    const la = luminance(a), lb = luminance(b);
    return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
}

// Hue in degrees [0, 360) and HSL saturation [0, 1].
function hueSat(hex) {
    const { r, g, b } = parseHex(hex);
    const R = r / 255, G = g / 255, B = b / 255;
    const max = Math.max(R, G, B), min = Math.min(R, G, B), d = max - min;
    const l = (max + min) / 2;
    if (d === 0)
        return { hue: 0, sat: 0 };
    const sat = d / (1 - Math.abs(2 * l - 1));
    let hue;
    if (max === R)
        hue = ((G - B) / d) % 6;
    else if (max === G)
        hue = (B - R) / d + 2;
    else
        hue = (R - G) / d + 4;
    hue = (hue * 60 + 360) % 360;
    return { hue: hue, sat: sat };
}

// Moves colour towards target in small steps until it reaches minRatio
// contrast against background (or reaches target).
function ensureContrast(colour, background, target, minRatio) {
    let out = colour;
    for (let t = 0.1; contrast(out, background) < minRatio && t <= 1.0001; t += 0.1)
        out = mix(colour, target, t);
    return out;
}

// Red, green, yellow, blue, magenta and cyan for terminal programs (P5-035),
// which give them a meaning (an error, a change, a warning). A palette taken
// from a wallpaper often has none of them: these stand in, tinted with the
// accent (terminalThemeLogic.js).
const TERMINAL_HUES = ["#F2777A", "#8FCB8F", "#F0C674", "#7AA2F7", "#C792EA", "#6FCFCF"];

// --- Palette validation and mapping ------------------------------------------------

// Checks a raw palette. Returns { ok, palette, error } with keys normalised to
// upper-case "#RRGGBB".
function validatePalette(raw) {
    if (raw === null || typeof raw !== "object" || Array.isArray(raw))
        return { ok: false, palette: null, error: "palette must be an object" };
    const out = {};
    for (const key of PALETTE_KEYS) {
        if (typeof raw[key] !== "string" || parseHex(raw[key]) === null)
            return { ok: false, palette: null, error: `palette.${key} must be a "#RRGGBB" colour` };
        out[key] = raw[key].toUpperCase();
    }
    return { ok: true, palette: out, error: "" };
}

// Parses the text of the palette file written by the mao-shell Wallust
// template. Returns { ok, palette, error }.
function parsePaletteText(text) {
    let raw;
    try {
        raw = JSON.parse(text);
    } catch (e) {
        return { ok: false, palette: null, error: `invalid JSON: ${e.message}` };
    }
    return validatePalette(raw);
}

// The hue colours of a dark16 palette: base 1-6 and bright 9-14.
function hueColours(p) {
    return [1, 2, 3, 4, 5, 6, 9, 10, 11, 12, 13, 14].map(i => p[`color${i}`]);
}

// Palette colour whose hue is closest to targetHue, preferring saturated ones.
function closestHue(p, targetHue) {
    let best = null, bestScore = Infinity;
    for (const c of hueColours(p)) {
        const { hue, sat } = hueSat(c);
        const dist = Math.min(Math.abs(hue - targetHue), 360 - Math.abs(hue - targetHue));
        const score = dist / 180 + (1 - sat) * 0.5;
        if (score < bestScore) {
            bestScore = score;
            best = c;
        }
    }
    return best;
}

function mostSaturated(colours) {
    return colours.reduce((a, b) => hueSat(b).sat > hueSat(a).sat ? b : a);
}

// Minimum contrast ratios against the surface (WCAG 2.1: 4.5 for body text,
// 3 for large text and non-text indicators).
const MIN_TEXT_CONTRAST = 4.5;
const MIN_INDICATOR_CONTRAST = 3.0;

// Maps a validated raw palette to the semantic colour roles.
// options.highContrast removes muting and translucency from text and borders.
function mapPalette(p, options) {
    const highContrast = !!(options && options.highContrast);
    const bg = p.background, fg = p.foreground;
    const surface = bg;
    const indicator = c => ensureContrast(c, surface, fg, MIN_INDICATOR_CONTRAST);

    const accent = indicator(mostSaturated([9, 10, 11, 12, 13, 14].map(i => p[`color${i}`])));
    const text = ensureContrast(fg, surface, fg, MIN_TEXT_CONTRAST);

    return {
        surface: surface,
        surfaceElevated: mix(bg, fg, highContrast ? 0.04 : 0.07),
        surfaceHovered: mix(bg, fg, highContrast ? 0.18 : 0.12),
        primary: indicator(p.color12),
        secondary: indicator(p.color10),
        accent: accent,
        text: text,
        textMuted: highContrast ? text : ensureContrast(mix(fg, bg, 0.3), surface, fg, MIN_TEXT_CONTRAST),
        textDisabled: highContrast ? mix(fg, bg, 0.3) : mix(fg, bg, 0.55),
        border: highContrast ? text : mix(bg, fg, 0.18),
        borderFocused: accent,
        success: indicator(closestHue(p, 130)),
        warning: indicator(closestHue(p, 40)),
        error: indicator(closestHue(p, 355)),
        info: indicator(closestHue(p, 210)),
        overlay: withAlpha(bg, 0.6),
        scrim: withAlpha(bg, 0.85)
    };
}

function rgbDistance(a, b) {
    const x = parseHex(a), y = parseHex(b);
    return Math.hypot(x.r - y.r, x.g - y.g, x.b - y.b);
}

// `count` colours of the palette to tell things apart in a chart, from the
// accent on: each the furthest from those before, vivid ones preferred. A palette with few hues adds
// lighter and darker ones of them; all stand out from the surface.
function categoryColours(p, count) {
    const own = hueColours(p).map(c => ensureContrast(c, p.background, p.foreground, MIN_INDICATOR_CONTRAST));
    const left = own.concat(own.map(c => mix(c, p.foreground, 0.5)), own.map(c => ensureContrast(mix(c, p.background, 0.4), p.background, p.foreground, 2)));
    const out = [mostSaturated(own)];
    while (out.length < count) {
        const near = c => (0.08 + hueSat(c).sat) * Math.min(...out.map(o => rgbDistance(o, c)));
        out.push(left.reduce((a, b) => near(b) > near(a) ? b : a));
    }
    return out;
}

// --- Non-colour tokens -----------------------------------------------------------
//
// Initial values; refined during visual design (ROADMAP Phase 5).

const BASE_TOKENS = {
    spacingSm: 4,
    spacing: 8,
    spacingMd: 12,
    spacingLg: 16,
    spacingXl: 24,

    radiusSm: 6,
    radius: 10,
    radiusLg: 16,
    radiusPill: 9999,

    // Width of the shared focus ring (FocusRing).
    focusRingWidth: 2,

    // Perimeter bars: fixed by design, the top bar slightly thicker
    // (COMPONENT_SPECS.md §5.3).
    barThickness: 30,
    barThicknessTop: 38,
    // Indicator line left on screen by an auto-hide bar (§5.2).
    barIndicatorThickness: 3,

    // Fonts: the system's defaults unless chosen in Settings → Appearance
    // (fonts.*, P5-015). Headings use the interface font unless chosen.
    font: "sans-serif",
    fontHeading: "sans-serif",
    fontMono: "monospace",
    textSizeSm: 11,
    textSize: 13,
    textSizeLg: 16,
    textSizeXl: 20,
    // Headings (P5-015): the largest size, semibold (Font.DemiBold).
    textSizeDisplay: 28,
    headingWeight: 600,
    // Base of icon sizes (Icon.qml): the text size before the text scale,
    // so icons follow the interface scale only (P5-015).
    iconSize: 13,

    // Motion (P5-001). Durations move things (position, size, scale) and are
    // 0 below the "full" level; fades keep a short duration with "reduced".
    durationFast: 120,
    durationNormal: 220,
    durationSlow: 400,
    fadeDuration: 180,
    // Organic motion: overshoot of elastic entrances (Easing.OutBack), spring
    // settings for SpringAnimation, and the delay between staggered items.
    elasticOvershoot: 1.3,
    spring: 4,
    damping: 0.3,
    staggerDelay: 35,
    // Opening of panels, dashboards and subpanels (P5-004, setting
    // animations.panelDuration); closing takes PANEL_CLOSE_SHARE of it.
    panelDuration: 800,
    panelCloseDuration: 300,
    // The workspaces widget's indicator sliding to another workspace
    // (setting animations.workspaceDuration).
    workspaceDuration: 450,
    // Blend from the old palette to the new one (a new wallpaper, P5-005);
    // a fade, so it stays short with reduced motion.
    paletteDuration: 900,
    // A new wallpaper from the selector (P5-005): each bar slides back in
    // from its side, `revealStagger` after the previous one, before the new
    // colours sweep over the frame in `paletteDuration`.
    revealDuration: 1100,
    revealStagger: 120,

    surfaceOpacity: 0.88,
    overlayOpacity: 0.6,
    disabledOpacity: 0.4,
    blurEnabled: true
};

const PANEL_DURATION_LIMITS = [200, 2000];
const WORKSPACE_DURATION_LIMITS = [100, 1500];
const PANEL_CLOSE_SHARE = 0.37;
// Visual profiles (appearanceLogic.js): "quick" motion's share of every
// duration, and "compact" density's spacing and bar thickness scales.
const QUICK_SHARE = 0.6;
const COMPACT_SPACING = 0.75;
const COMPACT_BAR = 0.85;
// A chosen font family: trimmed, without control characters, at most
// FONT_NAME_MAX long; "" or anything else means `fallback`. A family that is
// not installed is replaced by Qt with a similar one.
const FONT_NAME_MAX = 128;
function fontFamily(value, fallback) {
    if (typeof value !== "string")
        return fallback;
    // eslint-disable-next-line no-control-regex
    const name = value.replace(/[\u0000-\u001f\u007f]+/g, "").trim();
    return name === "" || name.length > FONT_NAME_MAX ? fallback : name;
}

// Interface and text scales (accessibility.uiScale, textScale; P5-015), in
// per cent.
const SCALE_LIMITS = [75, 200];

// A scale setting (per cent) as a factor within its limits; 1 when it is not
// a number.
function scaleFactor(value) {
    return durationSetting(value, SCALE_LIMITS, 100) / 100;
}

// A duration setting (ms) within its limits; `fallback` when it is not a
// number.
function durationSetting(value, limits, fallback) {
    if (typeof value !== "number" || !Number.isFinite(value))
        return fallback;
    return Math.round(Math.min(limits[1], Math.max(limits[0], value)));
}

// The panel opening duration (ms) from the setting.
function panelDuration(value) {
    return durationSetting(value, PANEL_DURATION_LIMITS, BASE_TOKENS.panelDuration);
}

// The motion level from the accessibility options: "off" when animations
// are turned off, "reduced" with reduced motion, else "full" (§8.8).
function motionLevel(opts) {
    if (opts?.animations === false)
        return "off";
    return opts?.reducedMotion ? "reduced" : "full";
}

// Builds every token from a raw palette and the accessibility options
// { reducedMotion, animations, highContrast, panelDuration, workspaceDuration,
// uiScale, textScale, fonts: { interface, headings, numbers } }
// and the visual profile's values in effect, `appearance`
// (appearanceLogic.effective: opacity, blur, density, motion; P5-013). An
// invalid palette falls back to FALLBACK_PALETTE. Accessibility wins over
// the profile. Returns { tokens, colors, paletteError }.
function buildTokens(rawPalette, options) {
    const opts = options || {};
    const look = opts.appearance || {};
    const checked = validatePalette(rawPalette);
    const palette = checked.ok ? checked.palette : validatePalette(FALLBACK_PALETTE).palette;
    const colors = mapPalette(palette, opts);

    const tokens = Object.assign({}, BASE_TOKENS);
    tokens.motion = motionLevel(opts);
    if (tokens.motion === "full" && look.motion === "reduced")
        tokens.motion = "reduced";
    tokens.panelDuration = panelDuration(opts.panelDuration);
    tokens.workspaceDuration = durationSetting(opts.workspaceDuration, WORKSPACE_DURATION_LIMITS, BASE_TOKENS.workspaceDuration);
    // Quick motion: every movement shorter.
    if (look.motion === "quick") {
        for (const key of ["durationFast", "durationNormal", "durationSlow", "panelDuration", "workspaceDuration", "revealDuration", "revealStagger", "staggerDelay"])
            tokens[key] = Math.round(tokens[key] * QUICK_SHARE);
    }
    tokens.panelCloseDuration = Math.round(tokens.panelDuration * PANEL_CLOSE_SHARE);
    // Density: spacing and bar thickness.
    if (look.density === "compact") {
        for (const key of ["spacingSm", "spacing", "spacingMd", "spacingLg", "spacingXl"])
            tokens[key] = Math.max(2, Math.round(tokens[key] * COMPACT_SPACING));
        tokens.barThickness = Math.round(tokens.barThickness * COMPACT_BAR);
        tokens.barThicknessTop = Math.round(tokens.barThicknessTop * COMPACT_BAR);
    }
    // Interface scale: every size; text scale: letters only.
    const ui = scaleFactor(opts.uiScale);
    const text = scaleFactor(opts.textScale);
    tokens.uiScale = ui;
    tokens.textScale = text;
    for (const key of ["spacingSm", "spacing", "spacingMd", "spacingLg", "spacingXl", "radiusSm", "radius", "radiusLg",
                       "barThickness", "barThicknessTop", "iconSize"])
        tokens[key] = Math.round(tokens[key] * ui);
    for (const key of ["focusRingWidth", "barIndicatorThickness"])
        tokens[key] = Math.max(1, Math.round(tokens[key] * ui));
    for (const key of ["textSizeSm", "textSize", "textSizeLg", "textSizeXl", "textSizeDisplay"])
        tokens[key] = Math.round(tokens[key] * ui * text);
    // Fonts.
    const fonts = opts.fonts || {};
    tokens.font = fontFamily(fonts.interface, BASE_TOKENS.font);
    tokens.fontHeading = fontFamily(fonts.headings, tokens.font);
    tokens.fontMono = fontFamily(fonts.numbers, BASE_TOKENS.fontMono);
    // Materials.
    if (typeof look.opacity === "number" && Number.isFinite(look.opacity))
        tokens.surfaceOpacity = Math.min(1, Math.max(0.5, look.opacity / 100));
    if (typeof look.blur === "boolean")
        tokens.blurEnabled = look.blur;
    if (tokens.motion !== "full") {
        tokens.workspaceDuration = 0;
        tokens.paletteDuration = tokens.motion === "reduced" ? 120 : 0;
        tokens.panelDuration = 0;
        tokens.panelCloseDuration = 0;
        tokens.revealDuration = 0;
        tokens.revealStagger = 0;
        tokens.durationFast = 0;
        tokens.durationNormal = 0;
        tokens.durationSlow = 0;
        tokens.elasticOvershoot = 0;
        tokens.staggerDelay = 0;
        tokens.fadeDuration = tokens.motion === "reduced" ? 120 : 0;
    }
    tokens.duration = tokens.durationNormal;
    if (opts.highContrast) {
        tokens.surfaceOpacity = 1.0;
        tokens.overlayOpacity = 0.85;
        tokens.blurEnabled = false;
    }
    return { tokens: tokens, colors: colors, paletteError: checked.ok ? "" : checked.error };
}
