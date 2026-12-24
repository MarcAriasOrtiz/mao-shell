.pragma library

// Maps TextLabel's semantic variants to ThemeService token names.
// Pure logic, no QML objects, so it can be unit tested.

const SIZES = {
    sm: "textSizeSm",
    normal: "textSize",
    lg: "textSizeLg",
    xl: "textSizeXl",
    display: "textSizeDisplay"
};

// Only tones whose contrast against `surface` the theme guarantees for text.
const TONES = {
    normal: "text",
    muted: "textMuted",
    disabled: "textDisabled"
};

const DEFAULT_SIZE = "normal";
const DEFAULT_TONE = "normal";

function lookup(table, value) {
    return typeof value === "string" && Object.prototype.hasOwnProperty.call(table, value) ? table[value] : "";
}

// Token name for a size variant, or "" when the variant is unknown.
function sizeToken(size) {
    return lookup(SIZES, size);
}

// Token name for a tone variant, or "" when the variant is unknown.
function toneToken(tone) {
    return lookup(TONES, tone);
}
