.pragma library

// Geometry of the launcher. Pure, so it can be unit tested.

const MIN_WIDTH = 360;
const MAX_WIDTH = 1400;
const MAX_ROWS = 8;

// Width from the configured percentage of the monitor (25 to 90).
function width(available, percent) {
    const p = typeof percent === "number" && isFinite(percent) ? Math.min(90, Math.max(25, percent)) : 45;
    return Math.max(0, Math.min(available, MAX_WIDTH, Math.max(MIN_WIDTH, Math.round(available * p / 100))));
}

// Rows shown: what fits, at most MAX_ROWS, and at least one for the empty state.
function rows(count, rowHeight, available) {
    const fit = Math.max(1, Math.floor(available / Math.max(1, rowHeight)));
    return Math.max(1, Math.min(count, MAX_ROWS, fit));
}
