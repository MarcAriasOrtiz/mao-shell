.pragma library
.import "monitorLogic.js" as Monitors

// Hyprland's settings from Settings (P5-031): the options of `hl.config`,
// the animations (`hl.animation`) and their curves (`hl.curve`). Pure, so it
// can be unit tested; HyprlandOptionService runs the commands.
//
// Configuration (`hyprland`), only what mao-shell sets; everything else is
// Hyprland's own:
//   options:    [{ name: "decoration:blur:size", value }], Hyprland's names;
//   animations: [{ leaf, enabled, speed, bezier, style }];
//   curves:     [{ name, points: [x0, y0, x1, y1] }].
//
// An option's kind is the key `hyprctl -j getoption` answers with: "bool",
// "int", "float", "str", "css" (gaps), "vec2" or "gradient". Its value here:
// a boolean, a number, a string, [x, y], and colours as "aarrggbb" (an "int"
// option can be one), gradients as "aarrggbb aarrggbb 45deg".
//
// Checked in a nested Hyprland 0.57.2 (2026-12-23): every option changed and
// read back through `hyprctl eval`; "-" in a name is "_" in Lua; `hl.config`
// does not stop at a refused value: the other calls of the same eval still
// apply and the answer names what was refused.

const MAX_OPTIONS = 407;
const MAX_ANIMATIONS = 64;
const MAX_CURVES = 64;
const NAME = /^[a-z][a-z0-9_-]*(:[a-z0-9_-]+){1,4}(\.[a-z_]+)?$/;
const WORD = /^[A-Za-z0-9_-]{1,64}$/;
const COLOR = /^[0-9a-f]{8}$/;
const GRADIENT = /^[0-9a-f]{8}( [0-9a-f]{8}){0,9}( -?\d{1,3}deg)?$/;

// Set elsewhere in mao-shell: one owner per option.
const OWNED = {
    "general:gaps_in": "windows", "general:gaps_out": "windows", "general:border_size": "windows", "decoration:rounding": "windows",
    "general:col.active_border": "windows", "general:col.inactive_border": "windows",
    "input:kb_layout": "keyboard", "input:kb_variant": "keyboard"
};
// Never set from here: they can leave the session unusable or lock hyprctl.
const UNSAFE = /^(debug|render|opengl|experimental|quirks):|^ecosystem:enforce_permissions$|^decoration:screen_shader$/;

// "" when mao-shell can set the option here, else why not: "name",
// "windows" or "keyboard" (the section that owns it), "unsafe".
function blocked(name) {
    if (typeof name !== "string" || name.length > 100 || !NAME.test(name))
        return "name";
    if (Object.prototype.hasOwnProperty.call(OWNED, name))
        return OWNED[name];
    return UNSAFE.test(name) ? "unsafe" : "";
}

function finite(n, max) {
    return typeof n === "number" && isFinite(n) && Math.abs(n) <= max;
}

function printable(text, max) {
    // eslint-disable-next-line no-control-regex
    return typeof text === "string" && text.length <= max && !/[\u0000-\u001f\u007f]/.test(text);
}

// An option as stored, or null.
function checkOption(raw) {
    if (blocked(raw?.name) !== "")
        return null;
    const v = raw.value;
    const ok = typeof v === "boolean" || finite(v, 1e9) || printable(v, 500)
        || (v !== null && typeof v === "object" && v.length === 2 && finite(v[0], 1e6) && finite(v[1], 1e6));
    return ok ? { name: raw.name, value: v !== null && typeof v === "object" ? [v[0], v[1]] : v } : null;
}

function checkAnimation(raw) {
    if (!WORD.test(raw?.leaf ?? "") || raw.leaf.startsWith("__") || typeof raw.enabled !== "boolean" || !finite(raw.speed, 1000) || raw.speed < 0
        || !WORD.test(raw.bezier ?? "") || !/^[A-Za-z]{0,20}( [0-9.]{1,6}%?)?$/.test(raw.style ?? ""))
        return null;
    return { leaf: raw.leaf, enabled: raw.enabled, speed: raw.speed, bezier: raw.bezier, style: raw.style ?? "" };
}

// Hyprland takes -1 to 2 for the height of a point; the time is 0 to 1.
function checkCurve(raw) {
    const p = raw?.points;
    if (!WORD.test(raw?.name ?? "") || p === null || typeof p !== "object" || p.length !== 4)
        return null;
    for (let i = 0; i < 4; i++) {
        if (!finite(p[i], 2) || p[i] < (i % 2 === 0 ? 0 : -1) || p[i] > (i % 2 === 0 ? 1 : 2))
            return null;
    }
    return { name: raw.name, points: [p[0], p[1], p[2], p[3]] };
}

// The valid entries of a list, the last of each key: { list, dropped }.
function valid(value, check, key, max) {
    const list = [];
    let dropped = 0;
    for (const raw of Array.isArray(value) ? value.slice(0, max) : []) {
        const entry = check(raw);
        if (entry === null) {
            dropped++;
            continue;
        }
        const at = list.findIndex(o => o[key] === entry[key]);
        if (at >= 0)
            list[at] = entry;
        else
            list.push(entry);
    }
    return { list: list, dropped: dropped };
}

// What the configuration asks for: { options, animations, curves, dropped }.
function settingsFrom(value) {
    const options = valid(value?.options, checkOption, "name", MAX_OPTIONS);
    const animations = valid(value?.animations, checkAnimation, "leaf", MAX_ANIMATIONS);
    const curves = valid(value?.curves, checkCurve, "name", MAX_CURVES);
    return { options: options.list, animations: animations.list, curves: curves.list,
        dropped: options.dropped + animations.dropped + curves.dropped };
}

// --- Hyprland's own values ------------------------------------------------------

// CommandRunner takes at most 64 arguments of 4096 characters: what is
// longer goes in pieces.
const PIECE = 3500;

// One getoption JSON per line for each name in the arguments (names joined
// by spaces, all of them matching NAME), then the animations.
const READ_SCRIPT = 'for o in $*; do hyprctl -j getoption "$o" | tr -d "\\n"; echo; done; hyprctl -j animations | tr -d "\\n"; echo';

function readCommand(names) {
    return ["sh", "-c", READ_SCRIPT, "sh"].concat(joined(names.filter(n => NAME.test(n)), " "));
}

// `parts` joined into as few pieces of at most PIECE characters as they fit.
function joined(parts, separator) {
    const out = [];
    for (const part of parts) {
        if (out.length > 0 && out[out.length - 1].length + part.length < PIECE)
            out[out.length - 1] += separator + part;
        else
            out.push(part);
    }
    return out;
}

// Writes a text (its pieces are the arguments after the file) privately.
const STORE_SCRIPT = 'f=$1; shift; umask 077; mkdir -p "${f%/*}" && printf "%s" "$@" > "$f.tmp" && mv -f "$f.tmp" "$f"';

function storeCommand(file, state) {
    return ["sh", "-c", STORE_SCRIPT, "sh", file].concat(JSON.stringify(state).match(/[^]{1,3500}/g));
}

// Each argument is one eval; an answer per line. hyprctl fails when Hyprland
// refuses a value, which the answers tell.
const APPLY_SCRIPT = 'for l in "$@"; do hyprctl eval "$l"; echo; done; true';

// READ_SCRIPT's output: { options: { <name>: { kind, value } }, animations:
// [{ leaf, overridden, enabled, speed, bezier, style }], curves }, or null
// when Hyprland did not answer.
function parseRead(text) {
    const options = {};
    let animations = null, curves = [];
    for (const line of String(text ?? "").split("\n")) {
        let o;
        try {
            o = JSON.parse(line);
        } catch (e) {
            continue;
        }
        if (Array.isArray(o)) {
            animations = (o[0] ?? []).map(a => ({ leaf: a.name, overridden: a.overridden === true, enabled: a.enabled, speed: a.speed, bezier: a.bezier, style: a.style }));
            curves = (o[1] ?? []).map(c => ({ name: c.name, points: [c.X0, c.Y0, c.X1, c.Y1] })).map(checkCurve).filter(c => c !== null);
            continue;
        }
        const kind = ["bool", "int", "float", "str", "css", "vec2", "gradient"].find(k => o !== null && typeof o === "object" && k in o);
        if (kind !== undefined && NAME.test(o.option ?? ""))
            options[o.option] = { kind: kind, value: o[kind] };
    }
    return animations === null ? null : { options: options, animations: animations, curves: curves };
}

// The state file or an empty one: Hyprland's own { options, animations (null:
// not read), curves }, and what mao-shell set: { leaves, setCurves }.
function parseState(text) {
    let s;
    try {
        s = JSON.parse(text || "{}");
    } catch (e) {
        s = {};
    }
    const object = o => o !== null && typeof o === "object" && !Array.isArray(o) ? o : {};
    const own = {};
    for (const [name, o] of Object.entries(object(object(s).options))) {
        if (blocked(name) === "" && luaValue(o?.kind, o?.value) !== null)
            own[name] = { kind: o.kind, value: o.value };
    }
    return { options: own, animations: Array.isArray(s?.animations) ? s.animations : null, 
        curves: (Array.isArray(s?.curves) ? s.curves : []).map(checkCurve).filter(c => c !== null),
        setCurves: Array.isArray(s?.setCurves) ? s.setCurves : [],
        leaves: Array.isArray(s?.leaves) ? s.leaves.filter(l => WORD.test(l)) : [] };
}

// Hyprland's own animation of `leaf` among `animations`: its own, or the one
// it inherits; null when unknown (a spring curve has no bezier).
const PARENTS = [
    [/^(windows)(In|Out|Move)$/], [/^(layers)(In|Out)$/], [/^(fadeLayers)(In|Out)$/], [/^(fadePopups)(In|Out)$/],
    [/^(workspaces)(In|Out)$/], [/^(specialWorkspace)(In|Out)$/], [/^(fade)[A-Z]\w*$/], [/^specialWorkspace$/, "workspaces"]
];

function parentOf(leaf) {
    for (const [pattern, name] of PARENTS) {
        const m = pattern.exec(leaf);
        if (m)
            return name ?? m[1];
    }
    return leaf === "global" ? "" : "global";
}

function ownAnimation(animations, leaf) {
    for (let at = leaf; at !== ""; at = parentOf(at)) {
        const a = (animations ?? []).find(o => o.leaf === at);
        if (a?.overridden)
            return checkAnimation({ leaf: leaf, enabled: a.enabled, speed: a.speed, bezier: a.bezier, style: at === leaf ? a.style : "" });
    }
    return null;
}

// --- Lua --------------------------------------------------------------------------

function luaNumber(n) {
    return String(Number(n.toFixed(6)));
}

function luaColor(hex) {
    return `"0x${hex}"`;
}

// `value` as the Lua of an option of `kind`, or null when it does not fit.
function luaValue(kind, value) {
    switch (kind) {
    case "bool":
        return typeof value === "boolean" ? String(value) : null;
    case "int":
        if (typeof value === "string")
            return COLOR.test(value) ? luaColor(value) : null;
        return Number.isInteger(value) ? String(value) : null;
    case "float":
        return finite(value, 1e9) ? luaNumber(value) : null;
    case "str":
        // Hyprland's word for an empty text.
        return printable(value, 500) ? Monitors.luaString(value === "[[EMPTY]]" ? "" : value) : null;
    case "css": {
        const n = (typeof value === "number" ? String(value) : String(value ?? "")).trim().split(/\s+/);
        if (![1, 4].includes(n.length) || !n.every(v => /^\d{1,4}$/.test(v)))
            return null;
        return n.length === 1 ? n[0] : `{ top = ${n[0]}, right = ${n[1]}, bottom = ${n[2]}, left = ${n[3]} }`;
    }
    case "vec2":
        return value !== null && typeof value === "object" && value.length === 2 && finite(value[0], 1e6) && finite(value[1], 1e6)
            ? `{ ${luaNumber(value[0])}, ${luaNumber(value[1])} }` : null;
    case "gradient": {
        if (typeof value !== "string" || !GRADIENT.test(value))
            return null;
        const parts = value.split(" ");
        const angle = parts[parts.length - 1].endsWith("deg") ? parseInt(parts.pop(), 10) : 0;
        return `{ colors = { ${parts.map(luaColor).join(", ")} }, angle = ${angle} }`;
    }
    }
    return null;
}

function same(kind, a, b) {
    const x = luaValue(kind, a);
    return x !== null && x === luaValue(kind, b);
}

function configCall(name, lua) {
    return `hl.config(${name.replace(/-/g, "_").split(/[:.]/).reduceRight((inner, part) => `{ ${part} = ${inner} }`, lua)})`;
}

function curveCall(c) {
    const p = c.points.map(luaNumber);
    return `hl.curve("${c.name}", { type = "bezier", points = { { ${p[0]}, ${p[1]} }, { ${p[2]}, ${p[3]} } } })`;
}

function animationCall(a) {
    return `hl.animation({ leaf = "${a.leaf}", enabled = ${a.enabled}, speed = ${luaNumber(a.speed)}, bezier = "${a.bezier}"${a.style !== "" ? `, style = "${a.style}"` : ""} })`;
}

// The names of `settings`' options whose own value is not in `state` yet.
function unread(settings, state) {
    return settings.options.map(o => o.name).filter(n => !(n in state.options));
}

// What to send: the settings, and Hyprland's own values for what mao-shell
// set before (in `state`) and no longer does. Returns { command (null when
// there is nothing to send), state (what to keep from now on), wrong (the
// names whose value does not fit their option) }.
function plan(settings, state) {
    const calls = [];
    const wrong = [];
    for (const name of Object.keys(state.options)) {
        const own = state.options[name];
        const wanted = settings.options.find(o => o.name === name);
        let lua = wanted ? luaValue(own.kind, wanted.value) : null;
        if (wanted && lua === null)
            wrong.push(name);
        // Its own value again; an unset acceleration has no name of its own.
        lua = lua ?? (name === "input:accel_profile" && own.value === "[[EMPTY]]" ? "\"adaptive\"" : luaValue(own.kind, own.value));
        if (lua !== null)
            calls.push(configCall(name, lua));
    }
    for (const name of settings.options.map(o => o.name).filter(n => !(n in state.options)))
        wrong.push(name);
    // A curve mao-shell no longer sets gets Hyprland's own points again.
    const curves = state.curves.filter(c => state.setCurves.includes(c.name) && !settings.curves.some(w => w.name === c.name)).concat(settings.curves);
    curves.filter(c => c.name !== "default" && c.name !== "linear").forEach(c => calls.push(curveCall(c)));
    const known = settings.curves.concat(state.curves).map(c => c.name).concat(["default", "linear"]);
    const leaves = (state.animations ?? []).map(a => a.leaf);
    for (const a of settings.animations) {
        if (!leaves.includes(a.leaf) || !known.includes(a.bezier))
            wrong.push(a.leaf);
        else
            calls.push(animationCall(a));
    }
    for (const leaf of state.leaves.filter(l => !settings.animations.some(a => a.leaf === l))) {
        const own = ownAnimation(state.animations, leaf);
        if (own !== null)
            calls.push(animationCall(own));
    }
    return {
        command: calls.length === 0 ? null : ["sh", "-c", APPLY_SCRIPT, "sh"].concat(joined(calls, " ").map(c => `(function() ${c} end)()`)),
        state: Object.assign({}, state, { leaves: settings.animations.map(a => a.leaf), setCurves: settings.curves.map(c => c.name) }),
        wrong: wrong
    };
}

// What Hyprland refused, from APPLY_SCRIPT's answers: { ok, refused } with
// Hyprland's Lua names ("decoration.blur.size") or animation leaves.
function evalResult(stdout) {
    const text = String(stdout ?? "").trim();
    const lines = text.split("\n").filter(l => l.trim() !== "");
    if (lines.length > 0 && lines.every(l => l.trim() === "ok"))
        return { ok: true, refused: [] };
    const refused = [];
    const pattern = /error setting '([a-z0-9_.]+)'|unknown config key '([a-z0-9_.]+)'|hl\.animation\("(\w+)"\)|hl\.curve\("([\w-]+)"\)/g;
    for (let m = pattern.exec(text); m !== null; m = pattern.exec(text))
        refused.push(m[1] ?? m[2] ?? m[3] ?? m[4]);
    return { ok: false, refused: Array.from(new Set(refused)) };
}
