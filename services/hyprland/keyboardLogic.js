.pragma library

// Pure logic of KeyboardLayoutService (P5-008): the keyboard layouts from
// `hyprctl -j devices` and the command that switches to the next one.

// { keyboard, layouts: [{ code, variant, label }], index, keymap } of the
// main keyboard (else the first one), or null when the output is not usable.
function parseDevices(text) {
    let data;
    try {
        data = JSON.parse(String(text));
    } catch (e) {
        return null;
    }
    const keyboards = Array.isArray(data?.keyboards) ? data.keyboards.filter(k => k && typeof k === "object") : [];
    if (keyboards.length === 0)
        return null;
    const main = keyboards.find(k => k.main === true) ?? keyboards[0];
    const codes = String(main.layout ?? "").split(",").map(s => s.trim());
    const variants = String(main.variant ?? "").split(",").map(s => s.trim());
    const layouts = codes.filter(code => code !== "").map((code, i) => ({ code: code, variant: variants[i] ?? "" }));
    if (layouts.length === 0)
        return null;
    for (const layout of layouts) {
        const same = layouts.filter(l => l.code === layout.code).length > 1;
        layout.label = layout.code.toUpperCase() + (same && layout.variant !== "" ? ` ${layout.variant}` : "");
    }
    const index = Number.isInteger(main.active_layout_index) && main.active_layout_index >= 0
        && main.active_layout_index < layouts.length ? main.active_layout_index : 0;
    return {
        keyboard: String(main.name ?? ""),
        layouts: layouts,
        index: index,
        keymap: String(main.active_keymap ?? "")
    };
}

// Next layout on every keyboard, so they stay together.
function switchCommand() {
    return ["hyprctl", "switchxkblayout", "all", "next"];
}

// Hyprland events after which the layouts are read again.
function refreshesOn(eventName) {
    return eventName === "activelayout" || eventName === "configreloaded";
}

// --- Chosen layouts (P5-029) ---------------------------------------------------
//
// keyboard.layouts: [{ layout, variant }] in order, at most MAX_LAYOUTS (xkb
// keeps four groups). mao-shell applies them to Hyprland itself; [] leaves
// Hyprland's own layouts alone.

const MAX_LAYOUTS = 4;
const RULES_FILE = "/usr/share/X11/xkb/rules/evdev.lst";

function validCode(code) {
    return typeof code === "string" && /^[a-z][a-z0-9_]{0,31}$/.test(code);
}

function validVariant(variant) {
    return typeof variant === "string" && (variant === "" || /^[A-Za-z0-9][A-Za-z0-9_-]{0,47}$/.test(variant));
}

// The layouts and variants xkb offers, from evdev.lst: { layouts: [{ code,
// name }], variants: { code: [{ variant, name }] } }.
function parseCatalog(text) {
    const out = { layouts: [], variants: {} };
    let section = "";
    for (const line of String(text ?? "").split("\n")) {
        if (line.startsWith("!")) {
            section = line.slice(1).trim();
            continue;
        }
        const m = /^\s+(\S+)\s+(.+?)\s*$/.exec(line);
        if (m === null)
            continue;
        if (section === "layout" && validCode(m[1])) {
            out.layouts.push({ code: m[1], name: m[2] });
        } else if (section === "variant" && validVariant(m[1])) {
            const v = /^([a-z][a-z0-9_]*):\s*(.+)$/.exec(m[2]);
            if (v === null)
                continue;
            if (!out.variants[v[1]])
                out.variants[v[1]] = [];
            out.variants[v[1]].push({ variant: m[1], name: v[2] });
        }
    }
    return out;
}

// Every layout and variant as one choice: [{ layout, variant, name }], the
// layout first, then its variants.
function choices(catalog) {
    const out = [];
    for (const l of catalog?.layouts ?? []) {
        out.push({ layout: l.code, variant: "", name: l.name });
        for (const v of catalog.variants?.[l.code] ?? [])
            out.push({ layout: l.code, variant: v.variant, name: v.name });
    }
    return out;
}

// Lower case without accents, for the search.
function fold(text) {
    return String(text ?? "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
}

// The choices matching `query` (every word in the name or the code), at most
// `limit`.
function search(all, query, limit) {
    const words = fold(query).split(/\s+/).filter(w => w !== "");
    const out = [];
    for (const c of all ?? []) {
        const hay = fold(`${c.name} ${c.layout} ${c.variant}`);
        if (words.every(w => hay.includes(w))) {
            out.push(c);
            if (out.length >= limit)
                break;
        }
    }
    return out;
}

// The name of one layout, or its code when unknown.
function nameOf(all, layout, variant) {
    return (all ?? []).find(c => c.layout === layout && c.variant === (variant ?? ""))?.name ?? (variant ? `${layout} (${variant})` : layout);
}

// keyboard.layouts checked: { value, error } (settings), the entries in
// order without repeats.
function checkLayouts(value) {
    if (!Array.isArray(value))
        return { value: value, error: "settings.error.type" };
    const out = [];
    for (const e of value) {
        if (e === null || typeof e !== "object" || !validCode(e.layout) || !validVariant(e.variant ?? ""))
            return { value: value, error: "settings.error.keyboardLayout" };
        if (!out.some(o => o.layout === e.layout && o.variant === (e.variant ?? "")))
            out.push({ layout: e.layout, variant: e.variant ?? "" });
    }
    return out.length > MAX_LAYOUTS ? { value: value, error: "settings.error.tooMany" } : { value: out, error: "" };
}

// The entries xkb knows (checked against the catalog), the rest dropped.
function known(list, catalog) {
    const codes = new Set((catalog?.layouts ?? []).map(l => l.code));
    return (list ?? []).filter(e => codes.has(e.layout)
        && (e.variant === "" || (catalog.variants?.[e.layout] ?? []).some(v => v.variant === e.variant)));
}

// Hyprland's kb_layout and kb_variant for a list.
function options(list) {
    return { layout: list.map(e => e.layout).join(","), variant: list.map(e => e.variant).join(",") };
}

// Whether Hyprland already has these layouts (parseDevices' layouts).
function sameLayouts(list, layouts) {
    return list.length === (layouts ?? []).length && list.every((e, i) => e.layout === layouts[i].code && e.variant === (layouts[i].variant ?? ""));
}

// The command that sets kb_layout and kb_variant: Lua through `hyprctl eval`
// (Hyprland with a Lua configuration) or `keyword` (hyprland.conf). The
// values are only checked codes, commas and dashes.
function applyCommand(opts, lua) {
    const safe = s => /^[A-Za-z0-9_,-]*$/.test(s);
    if (!safe(opts.layout) || !safe(opts.variant))
        return null;
    if (lua)
        return ["hyprctl", "eval", `hl.config({ input = { kb_layout = "${opts.layout}", kb_variant = "${opts.variant}" } })`];
    return ["hyprctl", "--batch", `keyword input:kb_layout ${opts.layout || "us"} ; keyword input:kb_variant ${opts.variant}`];
}

// Switches every keyboard to the layout at `index`.
function switchToCommand(index) {
    return ["hyprctl", "switchxkblayout", "all", String(Math.max(0, Math.floor(index)))];
}

// The "str" of `hyprctl -j getoption`, or null.
function parseOption(text) {
    try {
        const o = JSON.parse(String(text));
        return typeof o?.str === "string" ? o.str : null;
    } catch (e) {
        return null;
    }
}

// Hyprland's own kb_layout and kb_variant, kept once per Hyprland instance
// in $1 (a runtime file) before mao-shell first changes them, and printed:
// two `getoption -j` answers on two lines.
const SAVE_ORIGINAL_SCRIPT = 'f=$1; if [ ! -s "$f" ]; then umask 077; mkdir -p "${f%/*}" || exit 1; '
    + '{ hyprctl -j getoption input:kb_layout | tr -d "\\n"; echo; hyprctl -j getoption input:kb_variant | tr -d "\\n"; echo; } > "$f.tmp" && mv -f "$f.tmp" "$f" || exit 1; fi; cat "$f"';

// { layout, variant } from SAVE_ORIGINAL_SCRIPT's output, or null.
function parseOriginal(text) {
    const lines = String(text ?? "").split("\n").filter(l => l.trim() !== "");
    if (lines.length < 2)
        return null;
    const layout = parseOption(lines[0]);
    const variant = parseOption(lines[1]);
    return layout === null || variant === null ? null : { layout: layout, variant: variant };
}

// Whether `hyprctl eval` worked (Hyprland with a Lua configuration answers
// "ok"; older ones "unknown request").
function evalWorked(stdout) {
    return String(stdout ?? "").trim() === "ok";
}

// Where the layout at `wanted` ({ code, variant }) is in `list`, or -1.
function indexIn(list, wanted) {
    return wanted ? list.findIndex(e => e.layout === wanted.code && e.variant === (wanted.variant ?? "")) : -1;
}

// What the service applies from keyboard.layouts as stored: the valid
// entries in order without repeats, the first MAX_LAYOUTS.
function chosenFrom(value) {
    const out = [];
    for (const e of Array.isArray(value) ? value : []) {
        if (e === null || typeof e !== "object" || !validCode(e.layout) || !validVariant(e.variant ?? ""))
            continue;
        if (!out.some(o => o.layout === e.layout && o.variant === (e.variant ?? "")))
            out.push({ layout: e.layout, variant: e.variant ?? "" });
    }
    return out.slice(0, MAX_LAYOUTS);
}

// Prints the kept values ($1), nothing when none were kept (not an error).
const READ_ORIGINAL_SCRIPT = 'cat -- "$1" 2>/dev/null; true';
