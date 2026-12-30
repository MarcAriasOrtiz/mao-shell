.pragma library

// Global shortcuts registered by mao-shell with Hyprland's global shortcuts
// protocol (appid "mao-shell"). Pure data and helpers, so they can be tested.
//
// Each entry is { name, description, action, panel }:
//   action "togglePanel" toggles the panel `panel` (a widget id) on the
//   focused monitor; action "closePanel" closes the open panel; action
//   "openSettings" opens the settings window; "screenshot" starts a region
//   screenshot and "openScreenshots" opens the screenshot folder
//   (ScreenshotService).
// The user binds them in Hyprland, for example
//   hl.bind("SUPER + C", hl.dsp.global("mao-shell:panel-clock"))
// mao-shell never adds binds to the user's configuration itself.

const APP_ID = "mao-shell";

const SHORTCUTS = [
    { name: "panel-clock", description: "Toggle the clock panel", action: "togglePanel", panel: "clock" },
    { name: "launcher", description: "Toggle the launcher", action: "togglePanel", panel: "launcher" },
    { name: "assistant", description: "Toggle the assistant", action: "togglePanel", panel: "assistant" },
    { name: "power-menu", description: "Toggle the power menu", action: "togglePanel", panel: "power-menu" },
    { name: "dashboard", description: "Toggle the General Dashboard", action: "togglePanel", panel: "dashboard" },
    { name: "wallpapers", description: "Toggle the wallpaper selector", action: "togglePanel", panel: "wallpapers" },
    { name: "screenshot", description: "Take a screenshot of a region with flameshot", action: "screenshot", panel: "" },
    { name: "screenshot-folder", description: "Open the screenshot folder", action: "openScreenshots", panel: "" },
    { name: "panel-close", description: "Close the open panel", action: "closePanel", panel: "" },
    { name: "settings", description: "Open the settings window", action: "openSettings", panel: "" },
    { name: "lock", description: "Lock the session with mao-shell's lock screen", action: "lock", panel: "" }
];

// "action": a custom launcher action (P5-019), entry.keyword.
const ACTIONS = ["togglePanel", "closePanel", "openSettings", "screenshot", "openScreenshots", "lock", "action"];

// "" when the entry is valid, otherwise the reason.
function validate(entry) {
    if (entry === null || typeof entry !== "object")
        return "shortcut must be an object";
    if (typeof entry.name !== "string" || !/^[a-z][a-z0-9-]*$/.test(entry.name))
        return `invalid shortcut name "${entry.name}"`;
    if (typeof entry.description !== "string" || entry.description === "")
        return `shortcut "${entry.name}": missing description`;
    if (!ACTIONS.includes(entry.action))
        return `shortcut "${entry.name}": unknown action "${entry.action}"`;
    if (entry.action === "togglePanel" && (typeof entry.panel !== "string" || entry.panel === ""))
        return `shortcut "${entry.name}": togglePanel needs a panel`;
    return "";
}

// The full Hyprland name used in binds ("mao-shell:panel-clock").
function qualifiedName(entry) {
    return `${APP_ID}:${entry.name}`;
}

// ---------------------------------------------------------------------------
// Bind review (P4-029, COMPONENT_SPECS.md §29): which key the user bound to
// each mao-shell shortcut, the user's Hyprland binds and their conflicts.
// Read only: nothing here writes the Hyprland configuration.
//
// Live binds come from `hyprctl binds -j`. With a Lua configuration their
// argument is an opaque reference, so the key of a mao-shell shortcut is read
// from the configuration files (`hl.bind(<keys>, hl.dsp.global("mao-shell:x"))`)
// and confirmed against the live binds. With a hyprland.conf configuration
// the live argument is the shortcut's name itself.

// Hyprland modifier mask bits, in display order.
const MOD_BITS = [[64, "SUPER"], [4, "CTRL"], [8, "ALT"], [1, "SHIFT"], [2, "CAPS"], [16, "MOD2"], [32, "MOD3"], [128, "MOD5"]];
const MOD_ALIASES = { SUPER: "SUPER", WIN: "SUPER", LOGO: "SUPER", MOD4: "SUPER", META: "SUPER", CTRL: "CTRL", CONTROL: "CTRL",
    ALT: "ALT", MOD1: "ALT", SHIFT: "SHIFT", CAPS: "CAPS", MOD2: "MOD2", MOD3: "MOD3", MOD5: "MOD5" };
const MAX_FILES = 40;

function modsFromMask(mask) {
    const m = Number(mask) || 0;
    return MOD_BITS.filter(([bit]) => (m & bit) !== 0).map(([, name]) => name);
}

// "SUPER + ALT + D": modifiers in display order, then the key (letters upper case).
function combo(mods, key) {
    const order = MOD_BITS.map(([, name]) => name);
    const sorted = Array.from(new Set(mods)).sort((a, b) => order.indexOf(a) - order.indexOf(b));
    const k = String(key ?? "").trim();
    return sorted.concat([k.length === 1 ? k.toUpperCase() : k]).join(" + ");
}

// A key description as written in a configuration ("SUPER + ALT + D",
// "SUPER ALT, D" or "Print") in the canonical form of combo(), or "" when it
// cannot be read.
function parseCombo(text) {
    if (typeof text !== "string")
        return "";
    const parts = text.split(/[+,\s]+/).map(p => p.trim()).filter(p => p !== "");
    if (parts.length === 0)
        return "";
    const key = parts[parts.length - 1];
    const mods = [];
    for (const p of parts.slice(0, -1)) {
        const mod = MOD_ALIASES[p.toUpperCase()];
        if (mod === undefined)
            return "";
        mods.push(mod);
    }
    if (MOD_ALIASES[key.toUpperCase()] !== undefined && parts.length === 1)
        return "";
    return combo(mods, key);
}

// The dispatcher's name: "HL.Dispatcher(exec_cmd)" (Lua) or "exec" (conf).
function dispatcherName(value) {
    const text = String(value ?? "");
    const lua = /^HL\.Dispatcher\(([^)]*)\)$/.exec(text);
    return lua ? lua[1] : text;
}

// `hyprctl binds -j` output as [{ combo, submap, dispatcher, arg, mouse,
// release, description }]; null when it is not a list of binds.
function parseBinds(text) {
    let value;
    try {
        value = JSON.parse(text);
    } catch (e) {
        return null;
    }
    if (!Array.isArray(value))
        return null;
    return value.filter(b => b !== null && typeof b === "object" && typeof b.key === "string").map(b => ({
        combo: combo(modsFromMask(b.modmask), b.key),
        submap: typeof b.submap === "string" ? b.submap : "",
        dispatcher: dispatcherName(b.dispatcher),
        arg: typeof b.arg === "string" ? b.arg : "",
        mouse: b.mouse === true,
        release: b.release === true,
        description: typeof b.description === "string" ? b.description : ""
    }));
}

// Removes Lua comments ("--" to the end of the line, outside strings).
function stripLuaComments(text) {
    return String(text ?? "").split("\n").map(line => {
        let quote = "";
        for (let i = 0; i < line.length; i++) {
            const c = line[i];
            if (quote !== "") {
                if (c === "\\")
                    i++;
                else if (c === quote)
                    quote = "";
            } else if (c === "\"" || c === "'") {
                quote = c;
            } else if (c === "-" && line[i + 1] === "-") {
                return line.slice(0, i);
            }
        }
        return line;
    }).join("\n");
}

// Value of a Lua expression made of string literals and known local strings
// joined with "..", or null.
function luaString(expr, locals) {
    const parts = [];
    let rest = String(expr).trim();
    while (rest !== "") {
        const literal = /^("((?:[^"\\]|\\.)*)"|'((?:[^'\\]|\\.)*)')\s*/.exec(rest);
        const name = /^([A-Za-z_][A-Za-z0-9_]*)\s*/.exec(rest);
        if (literal) {
            parts.push((literal[2] ?? literal[3] ?? "").replace(/\\(.)/g, "$1"));
            rest = rest.slice(literal[0].length);
        } else if (name && Object.prototype.hasOwnProperty.call(locals, name[1])) {
            parts.push(locals[name[1]]);
            rest = rest.slice(name[0].length);
        } else {
            return null;
        }
        if (rest.startsWith(".."))
            rest = rest.slice(2).trim();
        else if (rest !== "")
            return null;
    }
    return parts.length > 0 ? parts.join("") : null;
}

// Splits the text of a call's arguments at its top-level commas.
function splitArgs(text) {
    const out = [];
    let depth = 0, quote = "", start = 0;
    for (let i = 0; i < text.length; i++) {
        const c = text[i];
        if (quote !== "") {
            if (c === "\\")
                i++;
            else if (c === quote)
                quote = "";
        } else if (c === "\"" || c === "'") {
            quote = c;
        } else if (c === "(" || c === "{" || c === "[") {
            depth++;
        } else if (c === ")" || c === "}" || c === "]") {
            if (depth === 0)
                return { args: out.concat([text.slice(start, i)]), end: i };
            depth--;
        } else if (c === "," && depth === 0) {
            out.push(text.slice(start, i));
            start = i + 1;
        }
    }
    return null;
}

// Reads one Lua configuration file. Returns { binds, requires }:
//   binds    - [{ combo, name }] for each hl.bind to a mao-shell global
//              shortcut; combo "" when its keys could not be worked out;
//   requires - module names passed to require().
function scanLua(text) {
    const source = stripLuaComments(text);
    const locals = {};
    const localRe = /\blocal\s+([A-Za-z_][A-Za-z0-9_]*)\s*=\s*([^\n]*)/g;
    let m;
    while ((m = localRe.exec(source)) !== null) {
        const value = luaString(m[2].replace(/;\s*$/, ""), locals);
        if (value !== null)
            locals[m[1]] = value;
    }
    const binds = [];
    const bindRe = /\bhl\.bind\s*\(/g;
    while ((m = bindRe.exec(source)) !== null) {
        const call = splitArgs(source.slice(m.index + m[0].length));
        if (call === null || call.args.length < 2)
            continue;
        const target = new RegExp(`hl\\.dsp\\.global\\s*\\(\\s*["']${APP_ID}:([a-z][a-z0-9-]*)["']\\s*\\)`).exec(call.args[1]);
        if (target === null)
            continue;
        const keys = luaString(call.args[0], locals);
        binds.push({ combo: keys === null ? "" : parseCombo(keys), name: target[1] });
    }
    const requires = [];
    const requireRe = /\brequire\s*\(?\s*["']([A-Za-z0-9_.\-]+)["']/g;
    while ((m = requireRe.exec(source)) !== null)
        requires.push(m[1]);
    return { binds: binds, requires: requires };
}

// The file of a required Lua module, relative to the configuration
// directory ("configs.keybindings" -> "configs/keybindings.lua"), or "".
function requirePath(module) {
    if (typeof module !== "string" || !/^[A-Za-z0-9_\-]+(\.[A-Za-z0-9_\-]+)*$/.test(module))
        return "";
    return `${module.split(".").join("/")}.lua`;
}

// Binds that share keys and submap with another one of the same kind
// (press or release, key or mouse): [{ combo, submap, binds }].
function conflicts(binds) {
    const groups = {};
    for (const b of binds ?? []) {
        const key = JSON.stringify([b.submap, b.combo, b.mouse, b.release]);
        (groups[key] = groups[key] ?? []).push(b);
    }
    return Object.values(groups).filter(g => g.length > 1).map(g => ({ combo: g[0].combo, submap: g[0].submap, binds: g }));
}

// One row per mao-shell shortcut: { name, qualified, combos, state }.
//   combos - keys bound to it;
//   state  - "bound" (active in Hyprland), "conflict" (active, but the keys
//            also do something else), "inactive" (in the configuration files
//            but not among the live binds: Hyprland has not reloaded them, or
//            the keys could not be read) or "unbound".
// `fileBinds` are scanLua's binds of every file read.
function overview(shortcuts, liveBinds, fileBinds) {
    const live = liveBinds ?? [];
    const globals = live.filter(b => b.dispatcher === "global" && b.submap === "");
    return (shortcuts ?? []).map(s => {
        const qualified = qualifiedName(s);
        // conf configurations name the shortcut in the live argument.
        const direct = globals.filter(b => b.arg === qualified).map(b => b.combo);
        const fromFiles = (fileBinds ?? []).filter(b => b.name === s.name).map(b => b.combo);
        const combos = Array.from(new Set(direct.concat(fromFiles.filter(c => c !== ""))));
        const active = combos.filter(c => globals.some(b => b.combo === c));
        let state = "unbound";
        if (active.length > 0)
            state = active.some(c => live.filter(b => b.combo === c && b.submap === "" && !b.mouse && !b.release).length > 1) ? "conflict" : "bound";
        else if (fromFiles.length > 0)
            state = "inactive";
        return { name: s.name, qualified: qualified, combos: combos, state: state };
    });
}
