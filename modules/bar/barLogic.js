.pragma library

// Bar visibility logic (COMPONENT_SPECS.md §5.2). Pure, so it can be unit
// tested.
//
// Modes, per bar (`bars.<edge>.visibility`):
//   "always"   - visible and reserving its space (default);
//   "autohide" - reserves no space; shows a thin indicator line and reveals
//                the bar while the pointer is on it;
//   "hidden"   - not shown, reserves no space, takes no input.

const MODES = ["always", "autohide", "hidden"];
const DEFAULT_MODE = "always";
// How long an auto-hide bar stays revealed after the pointer leaves it.
const HIDE_DELAY_MS = 700;
// Tolerance before a hover panel closes once the pointer has left both its
// trigger and the panel (COMPONENT_SPECS.md §7.2).
const PANEL_CLOSE_DELAY_MS = 300;

// Returns { mode, error }; an invalid value falls back to the default.
function visibilityMode(value) {
    if (value === undefined)
        return { mode: DEFAULT_MODE, error: "" };
    if (!MODES.includes(value))
        return { mode: DEFAULT_MODE, error: `invalid visibility ${JSON.stringify(value)}, using "${DEFAULT_MODE}"` };
    return { mode: value, error: "" };
}

// The bar's thickness on screen for a mode and reveal state.
function shownThickness(mode, revealed, full, indicator) {
    if (mode === "always")
        return full;
    if (mode === "hidden")
        return 0;
    return revealed ? full : indicator;
}

// Space reserved from normal windows: only "always" bars reserve.
function reservedThickness(mode, full) {
    return mode === "always" ? full : 0;
}

// Position of a panel along one axis: centred on `center`, kept inside
// [min, max]. When the room is smaller than the panel it starts at min.
function place(center, size, min, max) {
    if (max - min <= size)
        return min;
    return Math.min(Math.max(center - size / 2, min), max - size);
}

// Radius of an inner frame corner where two bars meet, given the thickness
// each shows (a, b) and their full thickness. It scales with the less shown
// bar, so a missing bar leaves no corner piece, a retracted auto-hide bar
// leaves only a hint of one, and the corner grows smoothly as the bar slides in.
function cornerRadius(a, fullA, b, fullB, radius) {
    if (!(fullA > 0 && fullB > 0))
        return 0;
    const ratio = Math.min(Math.max(a / fullA, 0), Math.max(b / fullB, 0), 1);
    return radius * ratio;
}
