.pragma library
.import "monitorLogic.js" as Monitors

// Window rules of Hyprland from Settings (P5-016): general rules for every
// window and rules for specific applications, applied live with
// `hyprctl eval` (`hl.window_rule`). Pure, so it can be unit tested;
// WindowRuleService runs the commands.
//
// A rule (configuration `windowRules.rules`, in order):
//   { name, enabled, match: { class, title }, props: { <key>: value } }
// `name`: letters, digits, ".", "_", "-"; `class` and `title`: Hyprland's
// regular expressions ("" is not matched on); a rule whose class matches
// every window (GENERAL_CLASSES) is general. `props` keys are those of PROPS
// (Hyprland's own names, plus `opacity_inactive`).
//
// Applying (checked in a nested Hyprland 0.57, 2026-12-22): a rule given
// again under the same name keeps the properties it is not given, so each
// change applies every rule under a new name `mao-<n>-<name>` and turns the
// previous ones off (`enabled = false`). Later rules win: general rules go
// first, then the others in their order. All of it is one
// `(function() ... end)()` expression, as `eval` returns what it is given;
// with many rules, several (monitorLogic.evalCommand).

const MAX_RULES = 200;
const NAME = /^[A-Za-z0-9._-]{1,64}$/;
const GENERAL_CLASSES = [".+", ".*", "^.*$", "^.+$"];

// The properties a rule can set: kind "bool", "int" (min, max), "opacity"
// (0 to 1), "color" ("#rrggbb"), "choice" (options), "size" ("W H", pixels
// or percent), "text" (pattern), "monitor" (a monitor's name, pattern;
// Settings offers the connected ones). `group`: "effects" or "behaviour".
const PROPS = [
    { key: "opacity", kind: "opacity", group: "effects" },
    { key: "opacity_inactive", kind: "opacity", group: "effects" },
    { key: "no_blur", kind: "bool", group: "effects" },
    { key: "no_shadow", kind: "bool", group: "effects" },
    { key: "border_size", kind: "int", min: 0, max: 20, group: "effects" },
    { key: "border_color", kind: "color", group: "effects" },
    { key: "rounding", kind: "int", min: 0, max: 40, group: "effects" },
    { key: "no_dim", kind: "bool", group: "effects" },
    { key: "dim_around", kind: "bool", group: "effects" },
    { key: "no_anim", kind: "bool", group: "effects" },
    { key: "opaque", kind: "bool", group: "effects" },
    { key: "xray", kind: "bool", group: "effects" },
    { key: "float", kind: "bool", group: "behaviour" },
    { key: "fullscreen", kind: "bool", group: "behaviour" },
    { key: "maximize", kind: "bool", group: "behaviour" },
    { key: "pin", kind: "bool", group: "behaviour" },
    { key: "center", kind: "bool", group: "behaviour" },
    { key: "size", kind: "size", group: "behaviour" },
    { key: "workspace", kind: "text", pattern: /^[A-Za-z0-9:_+-]{1,32}( silent)?$/, group: "behaviour" },
    { key: "monitor", kind: "monitor", pattern: /^[A-Za-z0-9_.-]{1,32}$/, group: "behaviour" },
    { key: "idle_inhibit", kind: "choice", options: ["none", "always", "focus", "fullscreen"], group: "behaviour" },
    { key: "keep_aspect_ratio", kind: "bool", group: "behaviour" },
    { key: "no_initial_focus", kind: "bool", group: "behaviour" }
];

function prop(key) {
    return PROPS.find(p => p.key === key) ?? null;
}

// A property value as stored, or undefined when it is not valid.
function checkValue(key, value) {
    const p = prop(key);
    if (p === null)
        return undefined;
    switch (p.kind) {
    case "bool":
        return typeof value === "boolean" ? value : undefined;
    case "int":
        return Number.isInteger(value) && value >= p.min && value <= p.max ? value : undefined;
    case "opacity":
        return typeof value === "number" && isFinite(value) && value >= 0 && value <= 1 ? Math.round(value * 100) / 100 : undefined;
    case "color":
        return typeof value === "string" && /^#[0-9a-fA-F]{6}$/.test(value) ? value.toLowerCase() : undefined;
    case "choice":
        return p.options.includes(value) ? value : undefined;
    case "size":
        return typeof value === "string" && /^\d{1,5}%? \d{1,5}%?$/.test(value.trim()) ? value.trim() : undefined;
    case "text":
    case "monitor":
        return typeof value === "string" && p.pattern.test(value) ? value : undefined;
    }
    return undefined;
}

// A match expression: printable, at most 200 characters.
function validPattern(text) {
    // eslint-disable-next-line no-control-regex
    return typeof text === "string" && text.length <= 200 && !/[\u0000-\u001f\u007f]/.test(text);
}

// A rule as stored, or null with the reason: { rule, error }.
function checkRule(raw) {
    if (raw === null || typeof raw !== "object")
        return { rule: null, error: "type" };
    if (typeof raw.name !== "string" || !NAME.test(raw.name))
        return { rule: null, error: "name" };
    const cls = raw.match?.class ?? "", title = raw.match?.title ?? "";
    if (!validPattern(cls) || !validPattern(title) || (cls === "" && title === ""))
        return { rule: null, error: "match" };
    const props = {};
    for (const key of Object.keys(raw.props ?? {})) {
        const v = checkValue(key, raw.props[key]);
        if (v === undefined)
            return { rule: null, error: `prop:${key}` };
        props[key] = v;
    }
    if (props.opacity_inactive !== undefined && props.opacity === undefined)
        return { rule: null, error: "prop:opacity_inactive" };
    return { rule: { name: raw.name, enabled: raw.enabled !== false, match: { class: cls, title: title }, props: props }, error: "" };
}

// The settings field check: the whole list, refused instead of dropped.
// { value, error } with a translation key.
function check(value) {
    if (!Array.isArray(value) || value.length > MAX_RULES)
        return { value: value, error: "settings.error.type" };
    const out = [];
    for (const raw of value) {
        const r = checkRule(raw);
        if (r.rule === null)
            return { value: value, error: "settings.error.windowRule" };
        if (out.some(o => o.name === r.rule.name))
            return { value: value, error: "settings.error.windowRuleName" };
        out.push(r.rule);
    }
    return { value: out, error: "" };
}

// What the service applies: the valid rules, logged by the caller when some
// are left out. { rules, dropped }.
function rulesFrom(value) {
    const rules = [];
    let dropped = 0;
    for (const raw of Array.isArray(value) ? value.slice(0, MAX_RULES) : []) {
        const r = checkRule(raw);
        if (r.rule === null || rules.some(o => o.name === r.rule.name))
            dropped++;
        else
            rules.push(r.rule);
    }
    return { rules: rules, dropped: dropped };
}

function isGeneral(rule) {
    return GENERAL_CLASSES.includes(rule?.match?.class ?? "") && (rule?.match?.title ?? "") === "";
}

// Lua string literal of `text` (checked by validPattern or a pattern).
function luaString(text) {
    return `"${String(text).replace(/\\/g, "\\\\").replace(/"/g, "\\\"")}"`;
}

// "rgb(rrggbb)" of "#rrggbb".
function rgb(hex) {
    return `rgb(${hex.slice(1)})`;
}

// The Lua fields of a rule's properties.
function luaProps(props) {
    const out = [];
    for (const p of PROPS) {
        const v = props[p.key];
        if (v === undefined || p.key === "opacity_inactive")
            continue;
        if (p.key === "opacity")
            out.push(`opacity = ${luaString(props.opacity_inactive !== undefined ? `${v} ${props.opacity_inactive}` : `${v}`)}`);
        else if (p.kind === "bool" || p.kind === "int")
            out.push(`${p.key} = ${v}`);
        else if (p.kind === "color")
            out.push(`${p.key} = ${luaString(rgb(v))}`);
        else
            out.push(`${p.key} = ${luaString(v)}`);
    }
    return out;
}

// The rules in the order they are applied: general first, then the others,
// each group in its own order; only enabled ones with properties.
function ordered(rules) {
    const on = rules.filter(r => r.enabled && Object.keys(r.props).length > 0);
    return on.filter(isGeneral).concat(on.filter(r => !isGeneral(r)));
}

// Hyprland's name of a rule in generation `generation`.
function appliedName(generation, rule) {
    return `mao-${generation}-${rule.name}`;
}

// `hyprctl eval` applying `rules` as generation `generation` and turning
// off the names in `previous`, or null when there is nothing to do.
// Returns { command, names }.
function applyCommand(rules, generation, previous) {
    const calls = [];
    for (const name of previous ?? [])
        calls.push(`hl.window_rule({ name = ${luaString(name)}, enabled = false })`);
    const names = [];
    for (const rule of ordered(rules)) {
        const name = appliedName(generation, rule);
        const match = [];
        if (rule.match.class !== "")
            match.push(`class = ${luaString(rule.match.class)}`);
        if (rule.match.title !== "")
            match.push(`title = ${luaString(rule.match.title)}`);
        calls.push(`hl.window_rule({ name = ${luaString(name)}, match = { ${match.join(", ")} }, ${luaProps(rule.props).join(", ")} })`);
        names.push(name);
    }
    if (calls.length === 0)
        return null;
    return { command: Monitors.evalCommand(calls), names: names };
}

// Whether `hyprctl eval` worked (Lua configuration: "ok").
function evalWorked(stdout) {
    return Monitors.evalWorked(stdout);
}

// --- Import (step 2): the user's own rules, read by windowRuleReader.lua ------

// A rule name of `raw` that fits NAME ("kitty no blur" -> "kitty-no-blur").
function cleanName(raw, index) {
    const name = String(raw ?? "").replace(/[^A-Za-z0-9._-]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 64);
    return name !== "" ? name : `rule-${index + 1}`;
}

// A property of a Hyprland rule as this file keeps it: { key: value } (one
// or two keys), or null when it is not one of PROPS or its value is not
// understood.
function importProp(key, value) {
    if (key === "opacity") {
        const parts = typeof value === "number" ? [value] : String(value ?? "").trim().split(/\s+/).filter(p => p !== "override");
        const nums = parts.map(Number);
        if (nums.length < 1 || nums.length > 2 || !nums.every(n => isFinite(n) && n >= 0 && n <= 1))
            return null;
        const out = { opacity: checkValue("opacity", nums[0]) };
        if (nums.length === 2)
            out.opacity_inactive = checkValue("opacity", nums[1]);
        return out;
    }
    if (key === "border_color") {
        const m = /^rgba?\(([0-9a-fA-F]{6})(?:[0-9a-fA-F]{2})?\)$/.exec(String(value ?? "").trim());
        return m ? { border_color: `#${m[1].toLowerCase()}` } : null;
    }
    if (key === "opacity_inactive")
        return null;
    const v = checkValue(key, value);
    return v === undefined ? null : { [key]: v };
}

// The user's rules from the reader's output: { rules, errors }, each rule
// { rule, original, issues, importable }: `rule` as mao-shell keeps it,
// `original` the name in the user's file, `issues` what does not come over
// ("match:<key>" for a match on something other than class and title, which
// makes it not importable; "prop:<key>" for a property mao-shell does not
// set, left out). A rule with no property left is not importable.
function parseUserRules(text) {
    const rules = [];
    const errors = [];
    const names = new Set();
    String(text ?? "").split("\n").forEach(line => {
        if (line.startsWith("error ")) {
            errors.push(line.slice(6));
            return;
        }
        let raw;
        try {
            raw = JSON.parse(line);
        } catch (e) {
            return;
        }
        if (raw === null || typeof raw !== "object")
            return;
        const issues = [];
        const match = { class: "", title: "" };
        for (const key of Object.keys(raw.match ?? {})) {
            if ((key === "class" || key === "title") && validPattern(raw.match[key]))
                match[key] = raw.match[key];
            else
                issues.push(`match:${key}`);
        }
        const props = {};
        for (const key of Object.keys(raw)) {
            if (key === "name" || key === "match" || key === "enabled")
                continue;
            const p = importProp(key, raw[key]);
            if (p === null)
                issues.push(`prop:${key}`);
            else
                Object.assign(props, p);
        }
        let name = cleanName(raw.name, rules.length);
        for (let n = 2; names.has(name); n++)
            name = `${cleanName(raw.name, rules.length).slice(0, 60)}-${n}`;
        names.add(name);
        const rule = { name: name, enabled: raw.enabled !== false, match: match, props: props };
        const importable = !issues.some(i => i.startsWith("match:")) && Object.keys(props).length > 0 && checkRule(rule).rule !== null;
        rules.push({ rule: rule, original: String(raw.name ?? ""), issues: issues, importable: importable });
    });
    return { rules: rules, errors: errors };
}

// `current` with `chosen` (rules from parseUserRules): a chosen rule whose
// name is already a mao-shell rule replaces it in its place (user decision
// 2026-12-22: importing a file replaces what it finds); the others are added
// after. At most MAX_RULES.
function withImported(current, chosen) {
    const out = (current ?? []).slice();
    for (const rule of chosen ?? []) {
        const at = out.findIndex(r => r.name === rule.name);
        if (at >= 0)
            out[at] = Object.assign({}, rule);
        else if (out.length < MAX_RULES)
            out.push(Object.assign({}, rule));
    }
    return out;
}

// --- Open windows' effects (step 3) --------------------------------------------

// The first window of each class from `hyprctl -j clients`: [{ class,
// address }], at most `max`, or null when the text is not that list.
function clientsOf(text, max) {
    let list;
    try {
        list = JSON.parse(text);
    } catch (e) {
        return null;
    }
    if (!Array.isArray(list))
        return null;
    const out = [];
    for (const c of list) {
        if (typeof c?.class !== "string" || c.class === "" || !/^0x[0-9a-fA-F]{1,16}$/.test(String(c.address ?? "")))
            continue;
        if (!out.some(o => o.class === c.class))
            out.push({ class: c.class, address: c.address });
        if (out.length >= max)
            break;
    }
    return out;
}

// Reads opacity and no_blur of each address given ("$@"): one line each,
// "<address> <opacity json> <no_blur json>".
const EFFECTS_SCRIPT = 'for a in "$@"; do printf "%s " "$a"; hyprctl -j getprop "address:$a" opacity | tr -d "\\n"; printf " "; '
    + 'hyprctl -j getprop "address:$a" no_blur | tr -d "\\n"; echo; done';

// [{ class, opacity, blur }] from EFFECTS_SCRIPT's output and the clients
// it was given; a value that could not be read is null.
function effectsOf(text, clients) {
    const out = [];
    for (const line of String(text ?? "").split("\n")) {
        const m = /^(0x[0-9a-fA-F]+) (\{.*?\}) (\{.*\})$/.exec(line.trim());
        if (!m)
            continue;
        const client = (clients ?? []).find(c => c.address === m[1]);
        if (!client)
            continue;
        let opacity = null, noBlur = null;
        try {
            opacity = JSON.parse(m[2]).opacity ?? null;
            noBlur = JSON.parse(m[3]).no_blur ?? null;
        } catch (e) {
            // Left unknown.
        }
        out.push({ class: client.class, opacity: typeof opacity === "number" ? opacity : null, blur: typeof noBlur === "boolean" ? !noBlur : null });
    }
    return out;
}

// A class match for exactly `cls` ("org.kde.dolphin" -> "^org\.kde\.dolphin$").
function exactClass(cls) {
    return `^${String(cls).replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}$`;
}

// A short summary of a rule's properties: [{ key, value }] in PROPS order
// (opacity with its inactive value), for the editor's list.
function summaryParts(props) {
    const out = [];
    for (const p of PROPS) {
        const v = props?.[p.key];
        if (v === undefined || p.key === "opacity_inactive")
            continue;
        if (p.key === "opacity")
            out.push({ key: p.key, value: props.opacity_inactive !== undefined ? `${Math.round(v * 100)}/${Math.round(props.opacity_inactive * 100)} %` : `${Math.round(v * 100)} %` });
        else
            out.push({ key: p.key, value: v });
    }
    return out;
}
