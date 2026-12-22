.pragma library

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
// `(function() ... end)()` expression, as `eval` returns what it is given.

const MAX_RULES = 200;
const NAME = /^[A-Za-z0-9._-]{1,64}$/;
const GENERAL_CLASSES = [".+", ".*", "^.*$", "^.+$"];

// The properties a rule can set: kind "bool", "int" (min, max), "opacity"
// (0 to 1), "color" ("#rrggbb"), "choice" (options), "size" ("W H", pixels
// or percent), "text" (pattern). `group`: "effects" or "behaviour".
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
    { key: "monitor", kind: "text", pattern: /^[A-Za-z0-9_.-]{1,32}$/, group: "behaviour" },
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
    return { command: ["hyprctl", "eval", `(function() ${calls.join(" ")} end)()`], names: names };
}

// Whether `hyprctl eval` worked (Lua configuration: "ok").
function evalWorked(stdout) {
    return String(stdout ?? "").trim() === "ok";
}
