.pragma library
.import "wallpaperLogic.js" as Wallpaper
.import "../theme/themeLogic.js" as Theme

// Palettes (COMPONENT_SPECS.md §8.3, P5-014): the chosen style and the
// user's own palettes. Pure, so it can be unit tested.
//
// A custom palette (palette.custom) is { id, name, background, foreground,
// color0..color15 }: id "custom-<n>", name what the user calls it. It is
// applied through `wallust cs -f pywal` with a file written for it, so the
// user's Wallust templates follow; it stays when the wallpaper changes.

const CUSTOM_PREFIX = "custom-";
const MAX_CUSTOM = 50;
const MAX_NAME = 40;
// Raw contrast asked of a custom palette before it is saved (WCAG 2.1, as
// the theme asks of its roles): text on the background, and the accent (the
// most saturated bright colour) on the background.
const MIN_TEXT = Theme.MIN_TEXT_CONTRAST;
const MIN_ACCENT = Theme.MIN_INDICATOR_CONTRAST;

// $1 the palette file, $2 its pywal JSON: written privately and at once,
// then applied.
const CUSTOM_APPLY_SCRIPT = 'umask 077; mkdir -p "${1%/*}" && printf "%s" "$2" > "$1.tmp" && mv -f "$1.tmp" "$1" && exec wallust ${MAO_WALLUST_DIR:+-d "$MAO_WALLUST_DIR"} cs -f pywal -s -q "$1"';

function isCustomId(id) {
    return typeof id === "string" && new RegExp(`^${CUSTOM_PREFIX}[1-9][0-9]{0,5}$`).test(id);
}

// A name: trimmed, 1..MAX_NAME characters, no control characters; "" when
// not valid.
function cleanName(name) {
    if (typeof name !== "string")
        return "";
    const n = name.trim();
    // eslint-disable-next-line no-control-regex
    return n.length === 0 || n.length > MAX_NAME || /[\u0000-\u001f\u007f]/.test(n) ? "" : n;
}

// One stored custom palette, or null when it is not valid.
function validateCustom(raw) {
    if (raw === null || typeof raw !== "object" || Array.isArray(raw) || !isCustomId(raw.id))
        return null;
    const name = cleanName(raw.name);
    const colours = Theme.validatePalette(raw);
    if (name === "" || !colours.ok)
        return null;
    return Object.assign({ id: raw.id, name: name }, colours.palette);
}

// palette.custom as stored: the valid ones, ids once each, at most
// MAX_CUSTOM. { palettes, dropped }.
function customList(raw) {
    const out = [];
    let dropped = 0;
    const seen = new Set();
    for (const entry of Array.isArray(raw) ? raw : []) {
        const p = validateCustom(entry);
        if (p === null || seen.has(p.id) || out.length >= MAX_CUSTOM) {
            dropped += 1;
            continue;
        }
        seen.add(p.id);
        out.push(p);
    }
    return { palettes: out, dropped: dropped };
}

function findCustom(customs, id) {
    return (customs ?? []).find(p => p.id === id) ?? null;
}

// palette.style: a Wallust variant id, a custom palette's id when it exists,
// or "" (the user's own Wallust mode, also for "normal" and the unknown).
function styleOf(value, customs) {
    if (isCustomId(value))
        return findCustom(customs, value) !== null ? value : "";
    return Wallpaper.styleOf(value);
}

function colours(palette) {
    const out = {};
    for (const k of Theme.PALETTE_KEYS)
        out[k] = palette[k];
    return out;
}

function nextId(customs) {
    let n = 0;
    for (const p of customs ?? [])
        n = Math.max(n, Number(p.id.slice(CUSTOM_PREFIX.length)));
    return `${CUSTOM_PREFIX}${n + 1}`;
}

// The contrast problems of `palette`: [{ what: "text" | "accent", ratio,
// min }], none when it can be saved.
function contrastProblems(palette) {
    const problems = [];
    const bg = palette.background;
    const text = Theme.contrast(palette.foreground, bg);
    if (text < MIN_TEXT)
        problems.push({ what: "text", ratio: Math.round(text * 10) / 10, min: MIN_TEXT });
    const accent = Theme.mostSaturated([9, 10, 11, 12, 13, 14].map(i => palette[`color${i}`]));
    const ratio = Theme.contrast(accent, bg);
    if (ratio < MIN_ACCENT)
        problems.push({ what: "accent", ratio: Math.round(ratio * 10) / 10, min: MIN_ACCENT });
    return problems;
}

// The list with a new palette, a copy of `source` (any palette) named
// `name`: { ok, list, id, error } (error: "name", "palette", "full").
function create(customs, source, name) {
    const n = cleanName(name);
    if (n === "")
        return { ok: false, list: customs, id: "", error: "name" };
    const c = Theme.validatePalette(source);
    if (!c.ok)
        return { ok: false, list: customs, id: "", error: "palette" };
    if ((customs ?? []).length >= MAX_CUSTOM)
        return { ok: false, list: customs, id: "", error: "full" };
    const id = nextId(customs);
    return { ok: true, list: (customs ?? []).concat([Object.assign({ id: id, name: n }, c.palette)]), id: id, error: "" };
}

function rename(customs, id, name) {
    const n = cleanName(name);
    if (n === "")
        return { ok: false, list: customs, error: "name" };
    if (findCustom(customs, id) === null)
        return { ok: false, list: customs, error: "unknown" };
    return { ok: true, list: customs.map(p => p.id === id ? Object.assign({}, p, { name: n }) : p), error: "" };
}

function remove(customs, id) {
    if (findCustom(customs, id) === null)
        return { ok: false, list: customs, error: "unknown" };
    return { ok: true, list: customs.filter(p => p.id !== id), error: "" };
}

// New colours for a palette, checked before saving: { ok, list, error,
// problems } (error: "unknown", "palette", "contrast").
function edit(customs, id, raw) {
    const old = findCustom(customs, id);
    if (old === null)
        return { ok: false, list: customs, error: "unknown", problems: [] };
    const c = Theme.validatePalette(Object.assign(colours(old), raw ?? {}));
    if (!c.ok)
        return { ok: false, list: customs, error: "palette", problems: [] };
    const problems = contrastProblems(c.palette);
    if (problems.length > 0)
        return { ok: false, list: customs, error: "contrast", problems: problems };
    return { ok: true, list: customs.map(p => p.id === id ? Object.assign({ id: id, name: old.name }, c.palette) : p), error: "", problems: [] };
}

// pywal's colour scheme format, for `wallust cs -f pywal`.
function pywalJson(palette) {
    const cs = {};
    for (let i = 0; i < 16; i++)
        cs[`color${i}`] = palette[`color${i}`];
    return JSON.stringify({
        special: { background: palette.background, foreground: palette.foreground, cursor: palette.foreground },
        colors: cs
    });
}
