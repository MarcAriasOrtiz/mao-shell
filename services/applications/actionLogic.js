.pragma library
.import "../../core/commandLogic.js" as Commands
.import "../../components/icons/iconLogic.js" as Icons
.import "../wallpaper/wallpaperLogic.js" as Wallpaper
.import "commandModeLogic.js" as CommandMode

// Custom launcher actions (COMPONENT_SPECS.md §19.9, P5-019): reading and
// checking `launcher.actions`, the mao-shell actions a step may run, and
// searching. Pure, so it can be unit tested. Nothing here runs anything.
//
// An action: {
//   name:        shown in the launcher (1..64 characters),
//   keyword:     typed to find it, and its shortcut's name
//                (`mao-shell:action-<keyword>`): a-z, 0-9 and "-", up to 32,
//   description: optional, up to 160 characters,
//   icon:        one of mao-shell's icons ("sparkles" otherwise),
//   confirm:     ask before running (true unless false),
//   shortcut:    register the global shortcut (false unless true),
//   steps:       [step], run in order, at most MAX_STEPS
// }
// A step is one of:
//   { type: "app", id: <desktop entry id> }
//   { type: "action", id: <mao-shell action id, see validAction> }
//   { type: "command", command: [program, arguments...] } (no shell)
//   { type: "open", target: <absolute path, ~/path or http(s) address> }
// Invalid steps are dropped; an action with no valid step, an invalid name
// or keyword, or a keyword already taken is dropped. Each drop is reported in
// `errors`, so the service can log it (an action without steps, still being
// made, is left out quietly).

const MAX_ACTIONS = 50;
const MAX_STEPS = 12;
const MAX_NAME = 64;
const MAX_DESCRIPTION = 160;
const MAX_TARGET = 1024;
const DEFAULT_ICON = "sparkles";
const STEP_TYPES = ["app", "action", "command", "open"];
const KEYWORD = /^[a-z0-9][a-z0-9-]{0,31}$/;
const APP_ID = /^[^\u0000-\u001f\/]{1,256}$/;

// mao-shell actions a step can run, in the order they are offered. Device
// actions (an audio device, a Bluetooth device) are written with their
// target: "sink:<node>", "source:<node>", "bt-connect:<address>",
// "bt-disconnect:<address>"; so are activity profiles, "activity:<name>"
// ("activity:" for none).
const ACTIONS = [
    "dnd:on", "dnd:off",
    "wifi:on", "wifi:off",
    "bluetooth:on", "bluetooth:off",
    "profile:minimal", "profile:glass", "profile:balanced", "profile:compact",
    "open:dashboard", "open:control", "open:power-menu", "open:wallpapers", "open:settings", "open:launcher",
    "clipboard:pause", "clipboard:resume",
    "lock",
    "session:suspend", "session:logout", "session:reboot", "session:shutdown"
].concat(Wallpaper.VARIANTS.map(v => `palette:${v.id}`));

const NODE = /^[A-Za-z0-9_.:@+-]{1,200}$/;
const ADDRESS = /^[0-9A-F]{2}(:[0-9A-F]{2}){5}$/;

function validAction(id) {
    if (typeof id !== "string")
        return false;
    if (ACTIONS.includes(id))
        return true;
    const i = id.indexOf(":");
    if (i < 0)
        return false;
    const kind = id.slice(0, i), target = id.slice(i + 1);
    if (kind === "sink" || kind === "source")
        return NODE.test(target);
    if (kind === "bt-connect" || kind === "bt-disconnect")
        return ADDRESS.test(target);
    // An activity profile (P5-018) by name; "activity:" alone is "None".
    if (kind === "activity")
        return target.length <= 40 && !/[\u0000-\u001f]/.test(target);
    return false;
}

// { kind, target } of an action id ("sink:alsa.x" -> sink, alsa.x).
function parseAction(id) {
    const text = String(id ?? "");
    const i = text.indexOf(":");
    return i < 0 ? { kind: text, target: "" } : { kind: text.slice(0, i), target: text.slice(i + 1) };
}

// A web address, an absolute path or a path in the home folder.
function validTarget(target) {
    if (typeof target !== "string" || target === "" || target.length > MAX_TARGET)
        return false;
    // eslint-disable-next-line no-control-regex
    if (/[\u0000-\u001f\u007f]/.test(target))
        return false;
    if (/^https?:\/\/[^\s/]+/.test(target))
        return !/\s/.test(target);
    if (target === "~" || target.startsWith("~/") || target.startsWith("/"))
        return !target.split("/").includes("..");
    return false;
}

// The target with "~" made the home folder, for xdg-open.
function expandTarget(target, home) {
    if (target === "~")
        return home;
    if (target.startsWith("~/"))
        return `${home}${target.slice(1)}`;
    return target;
}

// { step, error }: the step cleaned up, or null and why.
function checkStep(step) {
    const s = step !== null && typeof step === "object" ? step : {};
    if (!STEP_TYPES.includes(s.type))
        return { step: null, error: `unknown step type "${s.type}"` };
    if (s.type === "app")
        return APP_ID.test(s.id ?? "") ? { step: { type: "app", id: s.id }, error: "" } : { step: null, error: "invalid application id" };
    if (s.type === "action")
        return validAction(s.id) ? { step: { type: "action", id: s.id }, error: "" } : { step: null, error: `unknown mao-shell action "${s.id}"` };
    if (s.type === "command") {
        const invalid = Commands.validateCommand(s.command);
        return invalid === "" ? { step: { type: "command", command: s.command.slice() }, error: "" } : { step: null, error: `invalid command: ${invalid}` };
    }
    return validTarget(s.target) ? { step: { type: "open", target: s.target }, error: "" } : { step: null, error: "invalid file, folder or address" };
}

function text(value, max) {
    return typeof value === "string" ? value.trim().slice(0, max) : "";
}

// { actions, errors }: the valid actions of a `launcher.actions` value.
function normalize(list) {
    const actions = [], errors = [];
    if (!Array.isArray(list))
        return { actions: actions, errors: list === undefined || list === null ? [] : ["launcher.actions is not a list"] };
    const taken = new Set();
    for (let i = 0; i < list.length; i++) {
        const a = list[i] !== null && typeof list[i] === "object" ? list[i] : {};
        const label = typeof a.keyword === "string" && a.keyword !== "" ? `"${a.keyword}"` : `${i + 1}`;
        if (actions.length >= MAX_ACTIONS) {
            errors.push(`action ${label}: more than ${MAX_ACTIONS} actions`);
            continue;
        }
        const name = text(a.name, MAX_NAME);
        if (name === "") {
            errors.push(`action ${label}: no name`);
            continue;
        }
        if (typeof a.keyword !== "string" || !KEYWORD.test(a.keyword)) {
            errors.push(`action ${label}: invalid keyword`);
            continue;
        }
        if (taken.has(a.keyword)) {
            errors.push(`action ${label}: keyword already used`);
            continue;
        }
        const steps = [];
        const rawSteps = Array.isArray(a.steps) ? a.steps : [];
        for (let j = 0; j < rawSteps.length; j++) {
            if (steps.length >= MAX_STEPS) {
                errors.push(`action ${label}: more than ${MAX_STEPS} steps`);
                break;
            }
            const checked = checkStep(rawSteps[j]);
            if (checked.step === null)
                errors.push(`action ${label}, step ${j + 1}: ${checked.error}`);
            else
                steps.push(checked.step);
        }
        // An action being made in the settings has no steps yet: left out
        // without a word.
        if (steps.length === 0) {
            if (rawSteps.length > 0)
                errors.push(`action ${label}: no valid step`);
            continue;
        }
        taken.add(a.keyword);
        actions.push({
            name: name,
            keyword: a.keyword,
            description: text(a.description, MAX_DESCRIPTION),
            icon: typeof a.icon === "string" && Icons.NAMES.includes(a.icon) ? a.icon : DEFAULT_ICON,
            confirm: a.confirm !== false,
            shortcut: a.shortcut === true,
            steps: steps
        });
    }
    return { actions: actions, errors: errors };
}

// Lower case without accents, for comparison.
function fold(value) {
    return String(value ?? "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
}

// Actions for a launcher query: the exact keyword first, then names that
// start with the query, then the rest where every word is in the name,
// keyword or description. Under two characters only an exact keyword.
function search(actions, query, max) {
    const q = fold(query).trim();
    if (q === "")
        return [];
    const words = q.split(/\s+/);
    const scored = [];
    (actions ?? []).forEach((a, i) => {
        const name = fold(a.name);
        if (a.keyword === q) {
            scored.push({ a: a, rank: 0, i: i });
            return;
        }
        if (q.length < 2)
            return;
        const all = `${name} ${a.keyword} ${fold(a.description)}`;
        if (words.every(w => all.includes(w)))
            scored.push({ a: a, rank: name.startsWith(q) || a.keyword.startsWith(q) ? 1 : 2, i: i });
    });
    scored.sort((x, y) => x.rank - y.rank || x.i - y.i);
    return scored.slice(0, max ?? 4).map(s => s.a);
}

// The global shortcut of an action: "action-<keyword>".
function shortcutName(keyword) {
    return `action-${keyword}`;
}

// A command as one line for editing, quoted where needed.
function commandLine(command) {
    return (Array.isArray(command) ? command : []).map(w => {
        const word = String(w);
        if (word !== "" && !/[\s"']/.test(word))
            return word;
        return word.includes("'") ? `"${word}"` : `'${word}'`;
    }).join(" ");
}

// { command, error }: a line typed in the editor as an argument list (the
// command mode's reading: spaces separate, quotes group; no shell).
function parseCommand(line) {
    const tokens = CommandMode.tokenize(line);
    if (tokens.error !== "")
        return { command: [], error: tokens.error };
    if (tokens.words.length === 0)
        return { command: [], error: "empty" };
    const invalid = Commands.validateCommand(tokens.words);
    return invalid === "" ? { command: tokens.words, error: "" } : { command: [], error: "invalid" };
}

// A free keyword from a name ("Modo juego" -> "modo-juego"), not in `taken`.
function keywordFor(name, taken) {
    let base = fold(name).replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 28);
    if (base === "")
        base = "action";
    let keyword = base, n = 2;
    while ((taken ?? []).includes(keyword))
        keyword = `${base}-${n++}`;
    return keyword;
}

// The settings' check of a whole `launcher.actions` list (kind "actions"):
// { value, error }. Stricter than normalize: nothing is dropped, the list is
// refused instead. Actions without steps are allowed (still being made).
function check(list) {
    if (!Array.isArray(list) || list.length > MAX_ACTIONS)
        return { value: list, error: "settings.error.type" };
    const taken = new Set(), out = [];
    for (const raw of list) {
        const a = raw !== null && typeof raw === "object" ? raw : null;
        if (a === null || typeof a.name !== "string" || a.name.trim() === "" || a.name.length > MAX_NAME)
            return { value: list, error: "settings.error.actionName" };
        if (typeof a.keyword !== "string" || !KEYWORD.test(a.keyword))
            return { value: list, error: "settings.error.actionKeyword" };
        if (taken.has(a.keyword))
            return { value: list, error: "settings.error.actionKeywordTaken" };
        taken.add(a.keyword);
        const steps = Array.isArray(a.steps) ? a.steps : [];
        if (steps.length > MAX_STEPS)
            return { value: list, error: "settings.error.tooMany" };
        const checked = steps.map(checkStep);
        if (checked.some(c => c.step === null))
            return { value: list, error: "settings.error.actionStep" };
        out.push({
            name: a.name.trim(),
            keyword: a.keyword,
            description: text(a.description, MAX_DESCRIPTION),
            icon: typeof a.icon === "string" && Icons.NAMES.includes(a.icon) ? a.icon : DEFAULT_ICON,
            confirm: a.confirm !== false,
            shortcut: a.shortcut === true,
            steps: checked.map(c => c.step)
        });
    }
    return { value: out, error: "" };
}

// How a mao-shell action is named: { key, params, paramKeys }. The name is
// the translation of `key` with `params`, and with each of `paramKeys`
// translated first (a profile's or palette's own name).
const LABELS = {
    "dnd:on": "dndOn", "dnd:off": "dndOff", "wifi:on": "wifiOn", "wifi:off": "wifiOff",
    "bluetooth:on": "bluetoothOn", "bluetooth:off": "bluetoothOff",
    "open:dashboard": "dashboard", "open:control": "control", "open:power-menu": "powerMenu",
    "open:wallpapers": "wallpapers", "open:settings": "settings", "open:launcher": "launcher",
    "clipboard:pause": "clipboardPause", "clipboard:resume": "clipboardResume", "lock": "lock",
    "session:suspend": "suspend", "session:logout": "logout", "session:reboot": "reboot", "session:shutdown": "shutdown"
};

function label(id) {
    if (Object.prototype.hasOwnProperty.call(LABELS, id))
        return { key: `launcher.action.${LABELS[id]}`, params: {}, paramKeys: {} };
    const a = parseAction(id);
    if (a.kind === "profile")
        return { key: "launcher.action.profile", params: {}, paramKeys: { name: `settings.option.appearance.profile.${a.target}` } };
    if (a.kind === "palette")
        return { key: "launcher.action.palette", params: {}, paramKeys: { name: `settings.palettes.variant.${a.target}` } };
    if (a.kind === "activity")
        return a.target === "" ? { key: "launcher.action.activityNone", params: {}, paramKeys: {} }
            : { key: "launcher.action.activity", params: { name: a.target }, paramKeys: {} };
    const device = { sink: "sink", source: "source", "bt-connect": "btConnect", "bt-disconnect": "btDisconnect" }[a.kind];
    if (device !== undefined)
        return { key: `launcher.action.${device}`, params: { device: a.target }, paramKeys: {} };
    return { key: "", params: { id: id }, paramKeys: {} };
}
