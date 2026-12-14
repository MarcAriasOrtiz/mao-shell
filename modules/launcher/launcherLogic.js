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

// Modes (P5-025): each is chosen by a prefix typed before the query, or by
// its button, which writes that prefix. "apps" has none.
const MODES = [
    { id: "apps", prefix: "", icon: "apps" },
    { id: "windows", prefix: "w ", icon: "dashboard" },
    { id: "calc", prefix: "c ", icon: "calculator" },
    { id: "files", prefix: "f ", icon: "folder" },
    { id: "clip", prefix: "v ", icon: "clipboard" },
    { id: "cmd", prefix: "!", icon: "terminal" }
];

const PREFIXES = [
    { id: "cmd", re: /^!/ },
    { id: "calc", re: /^c\s+/ },
    { id: "files", re: /^f\s+/ },
    { id: "clip", re: /^v\s+/ },
    { id: "windows", re: /^w\s+/ }
];

// The mode the text is in.
function modeOf(text) {
    const t = String(text ?? "");
    return PREFIXES.find(p => p.re.test(t))?.id ?? "apps";
}

// The text without its mode's prefix.
function queryOf(text) {
    const t = String(text ?? "");
    const p = PREFIXES.find(q => q.re.test(t));
    return p ? t.replace(p.re, "") : t;
}

// The text that puts the launcher in `mode`, keeping what was typed.
function switchText(text, mode) {
    const m = MODES.find(x => x.id === mode) ?? MODES[0];
    return m.prefix + queryOf(text);
}

// The mode `step` places away, wrapping around.
function cycleMode(mode, step) {
    const i = Math.max(0, MODES.findIndex(m => m.id === mode));
    const n = MODES.length;
    return MODES[(((i + step) % n) + n) % n].id;
}

// The query of the windows mode ("w "), or null.
function windowQuery(text) {
    return modeOf(text) === "windows" ? queryOf(text) : null;
}

// Windows ({ id, appId, title, activated }) whose title or application
// contains every word of the query, case ignored, in their order.
function searchWindows(windows, query) {
    const words = String(query ?? "").toLowerCase().split(/\s+/).filter(w => w !== "");
    return (windows ?? []).filter(w => {
        const hay = `${w.title ?? ""} ${w.appId ?? ""}`.toLowerCase();
        return words.every(word => hay.includes(word));
    });
}

// The applications of the row shown before typing: the favourites (ids, in
// their order) then the most recently launched, without repeats and only
// those installed, at most `max`.
function quickApps(apps, favorites, recent, max) {
    const byId = new Map((apps ?? []).map(a => [a.id, a]));
    const out = [];
    for (const id of (favorites ?? []).concat(recent ?? [])) {
        if (out.length >= max)
            break;
        const app = byId.get(id);
        if (app !== undefined && !out.includes(app))
            out.push(app);
    }
    return out;
}
