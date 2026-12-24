.pragma library

// Window look of Hyprland from Settings (P5-030): gaps, border size,
// rounding and, optionally, the border colours from the palette. Pure, so it
// can be unit tested. WindowLookService runs the commands.
//
// Settings (`windows`): gapsIn, gapsOut, borderSize, rounding are pixels, -1
// for Hyprland's own; paletteBorders paints the borders with the palette's
// color3 (active window) and color0 (the others), as the user's theme.lua
// does at load (user decision 2026-12-22).
//
// Hyprland's own values are kept once per instance (SAVE_ORIGINAL_SCRIPT,
// `hyprctl -j getoption`, one JSON object per line) and put back when nothing
// is set any more. Applied through `hyprctl eval` (Lua configuration): gaps
// as an integer or { top, right, bottom, left }, colours as
// { colors = { "0xAARRGGBB", ... }, angle = <deg> } (checked in a nested
// Hyprland 0.57, 2026-12-22). A hyprland.conf configuration is not handled.

const MAX = { gapsIn: 60, gapsOut: 60, borderSize: 20, rounding: 40 };
const NUMBERS = ["gapsIn", "gapsOut", "borderSize", "rounding"];

// Each option: its key here, Hyprland's name for getoption and its Lua path.
const OPTIONS = [
    { key: "gapsIn", option: "general:gaps_in", lua: ["general", "gaps_in"] },
    { key: "gapsOut", option: "general:gaps_out", lua: ["general", "gaps_out"] },
    { key: "borderSize", option: "general:border_size", lua: ["general", "border_size"] },
    { key: "rounding", option: "decoration:rounding", lua: ["decoration", "rounding"] },
    { key: "activeBorder", option: "general:col.active_border", lua: ["general", "col", "active_border"] },
    { key: "inactiveBorder", option: "general:col.inactive_border", lua: ["general", "col", "inactive_border"] }
];

// The settings as the service uses them: { gapsIn, gapsOut, borderSize,
// rounding (an integer, or -1 for Hyprland's own), paletteBorders }.
function settingsFrom(value) {
    const out = { paletteBorders: value?.paletteBorders === true };
    for (const key of NUMBERS) {
        const n = value?.[key];
        out[key] = Number.isInteger(n) && n >= 0 && n <= MAX[key] ? n : -1;
    }
    return out;
}

// Whether any setting asks for a value of mao-shell's.
function anySet(settings) {
    return settings.paletteBorders || NUMBERS.some(k => settings[k] >= 0);
}

// "0xAARRGGBB" of a palette colour "#RRGGBB", or null.
function argb(hex) {
    const m = /^#([0-9a-fA-F]{6})$/.exec(String(hex ?? ""));
    return m ? `0xff${m[1].toLowerCase()}` : null;
}

// Keeps Hyprland's own values in "$1" the first time (one getoption JSON per
// line), then prints them.
const SAVE_ORIGINAL_SCRIPT = 'f=$1; shift; if [ ! -s "$f" ]; then umask 077; mkdir -p "${f%/*}" || exit 1; '
    + '{ for o in "$@"; do hyprctl -j getoption "$o" | tr -d "\\n"; echo; done; } > "$f.tmp" && mv -f "$f.tmp" "$f" || exit 1; fi; cat -- "$f"';
const READ_ORIGINAL_SCRIPT = 'cat -- "$1" 2>/dev/null; true';

function optionNames() {
    return OPTIONS.map(o => o.option);
}

// A value of `hyprctl -j getoption` as this file applies it: an integer, a
// gap { top, right, bottom, left }, a gradient { colors, angle }, or null.
function parseValue(o) {
    if (Number.isInteger(o?.int))
        return o.int;
    if (typeof o?.css === "string") {
        const n = o.css.trim().split(/\s+/).map(Number);
        if (n.length !== 4 || !n.every(v => Number.isInteger(v) && v >= 0))
            return null;
        return n.every(v => v === n[0]) ? n[0] : { top: n[0], right: n[1], bottom: n[2], left: n[3] };
    }
    if (typeof o?.gradient === "string") {
        const parts = o.gradient.trim().split(/\s+/);
        const angle = /^(-?\d+)deg$/.exec(parts[parts.length - 1] ?? "");
        const colors = (angle ? parts.slice(0, -1) : parts);
        if (colors.length === 0 || !colors.every(c => /^[0-9a-fA-F]{8}$/.test(c)))
            return null;
        return { colors: colors.map(c => `0x${c.toLowerCase()}`), angle: angle ? Number(angle[1]) : 0 };
    }
    return null;
}

// Hyprland's own values from SAVE_ORIGINAL_SCRIPT's output: { key: value }
// for every option, or null when one is missing.
function parseOriginal(text) {
    const out = {};
    for (const line of String(text ?? "").split("\n")) {
        let o;
        try {
            o = JSON.parse(line);
        } catch (e) {
            continue;
        }
        const option = OPTIONS.find(x => x.option === o?.option);
        const value = option ? parseValue(o) : null;
        if (option && value !== null)
            out[option.key] = value;
    }
    return OPTIONS.every(o => o.key in out) ? out : null;
}

// What Hyprland should have: the settings over Hyprland's own values
// (`original`), the borders from `palette` ({ color0, color3 }) when
// paletteBorders is on and both colours are valid.
function desired(settings, original, palette) {
    const out = Object.assign({}, original);
    for (const key of NUMBERS) {
        if (settings[key] >= 0)
            out[key] = settings[key];
    }
    const active = argb(palette?.color3), inactive = argb(palette?.color0);
    if (settings.paletteBorders && active !== null && inactive !== null) {
        out.activeBorder = { colors: [active], angle: 0 };
        out.inactiveBorder = { colors: [inactive], angle: 0 };
    }
    return out;
}

// A value as Lua, or null when it is not one this file makes.
function luaValue(v) {
    if (Number.isInteger(v) && v >= 0)
        return String(v);
    if (v !== null && typeof v === "object" && Array.isArray(v.colors)) {
        if (v.colors.length === 0 || !v.colors.every(c => /^0x[0-9a-f]{8}$/.test(c)) || !Number.isInteger(v.angle))
            return null;
        return `{ colors = { ${v.colors.map(c => `"${c}"`).join(", ")} }, angle = ${v.angle} }`;
    }
    if (v !== null && typeof v === "object" && ["top", "right", "bottom", "left"].every(k => Number.isInteger(v[k]) && v[k] >= 0))
        return `{ top = ${v.top}, right = ${v.right}, bottom = ${v.bottom}, left = ${v.left} }`;
    return null;
}

// `hyprctl eval` applying `values` ({ key: value }, any subset of OPTIONS),
// or null when a value is invalid or there is nothing to apply.
function applyCommand(values) {
    const tree = {};
    let count = 0;
    for (const o of OPTIONS) {
        if (!(o.key in values))
            continue;
        const lua = luaValue(values[o.key]);
        if (lua === null)
            return null;
        let node = tree;
        for (const part of o.lua.slice(0, -1))
            node = node[part] = node[part] ?? {};
        node[o.lua[o.lua.length - 1]] = lua;
        count++;
    }
    if (count === 0)
        return null;
    const write = node => `{ ${Object.keys(node).map(k => `${k} = ${typeof node[k] === "string" ? node[k] : write(node[k])}`).join(", ")} }`;
    return ["hyprctl", "eval", `hl.config(${write(tree)})`];
}

// Whether `hyprctl eval` worked (Lua configuration: "ok").
function evalWorked(stdout) {
    return String(stdout ?? "").trim() === "ok";
}

// Hyprland's current value of a number option for Settings ("4"; a gap with
// different sides "4 8 4 8"), "" when unknown.
function shownValue(value) {
    if (Number.isInteger(value))
        return String(value);
    if (value !== null && typeof value === "object" && "top" in value)
        return `${value.top} ${value.right} ${value.bottom} ${value.left}`;
    return "";
}
