.pragma library

.import "moduleRegistry.js" as Modules

// Bar widget registry and distribution logic, shared by the bar module and
// the settings (P4-028). Pure: no I/O and
// no QML objects, so it can be unit tested.
//
// Registry entry: { type, path, orientations, defaults }
//   type         - identifier used in the configuration;
//   path         - widget QML file, relative to the shell directory;
//   orientations - ["horizontal"] (top and bottom bars), ["vertical"] (left
//                  and right bars) or both;
//   defaults     - default settings; they also define the allowed setting
//                  keys and their types;
//   limits       - optional, for the settings window: [min, max] of a number
//                  setting, or the maximum length of a text one;
//   size         - optional: the number setting with limits that sets the
//                  widget's length along the bar (edit mode resizes it);
//   shared       - optional: a configuration group whose values every widget
//                  of the type receives in `settings`, under its own
//                  (Settings has a section for each, user decision
//                  2026-12-07; Bars only places widgets).
//
// Distribution (configuration `bars.<edge>.widgets`): a list of
//   { type, id, section, enabled, settings }
//   type     - a registered type (required);
//   id       - unique across all bars (default "<edge>-<index>");
//   section  - "start", "center" or "end" (default "start");
//   enabled  - default true;
//   settings - overrides of the type's defaults.

const WIDGETS = [
    { type: "clock", path: "modules/bar/widgets/Clock.qml", orientations: ["horizontal", "vertical"], defaults: {}, shared: "clock" },
    { type: "workspaces", path: "modules/bar/widgets/Workspaces.qml", orientations: ["horizontal", "vertical"], defaults: {}, shared: "workspaces" },
    { type: "window-title", path: "modules/bar/widgets/ActiveWindow.qml", orientations: ["horizontal"], defaults: { maxWidth: 360, minWidth: 80 }, limits: { maxWidth: [40, 1200], minWidth: [0, 600] }, size: "maxWidth" },
    { type: "performance", path: "modules/bar/widgets/Performance.qml", orientations: ["horizontal", "vertical"], defaults: {}, shared: "performance" },
    { type: "updates", path: "modules/bar/widgets/Updates.qml", orientations: ["horizontal", "vertical"], defaults: {} },
    { type: "notifications", path: "modules/bar/widgets/Notifications.qml", orientations: ["horizontal", "vertical"], defaults: {} },
    { type: "tray", path: "modules/bar/widgets/Tray.qml", orientations: ["horizontal", "vertical"], defaults: {} },
    { type: "power", path: "modules/bar/widgets/PowerButton.qml", orientations: ["horizontal", "vertical"], defaults: {} },
    { type: "screenshot", path: "modules/bar/widgets/Screenshot.qml", orientations: ["horizontal", "vertical"], defaults: {}, shared: "screenshotWidget" },
    { type: "clipboard", path: "modules/bar/widgets/ClipboardButton.qml", orientations: ["horizontal", "vertical"], defaults: {} },
    { type: "dnd", path: "modules/bar/widgets/DoNotDisturb.qml", orientations: ["horizontal", "vertical"], defaults: {} },
    { type: "keep-awake", path: "modules/bar/widgets/KeepAwake.qml", orientations: ["horizontal", "vertical"], defaults: {} },
    { type: "keyboard-layout", path: "modules/bar/widgets/KeyboardLayout.qml", orientations: ["horizontal", "vertical"], defaults: {}, shared: "keyboard" },
    { type: "open-apps", path: "modules/bar/widgets/OpenApps.qml", orientations: ["horizontal", "vertical"], defaults: {} },
    { type: "app-menu", path: "modules/bar/widgets/AppMenu.qml", orientations: ["horizontal", "vertical"], defaults: {} },
    { type: "dashboard", path: "modules/bar/widgets/DashboardButton.qml", orientations: ["horizontal", "vertical"], defaults: {} },
    { type: "audio", path: "modules/bar/widgets/Audio.qml", orientations: ["horizontal", "vertical"], defaults: {}, shared: "audio" },
    { type: "network", path: "modules/bar/widgets/Network.qml", orientations: ["horizontal", "vertical"], defaults: {}, shared: "networkWidget" },
    { type: "bluetooth", path: "modules/bar/widgets/Bluetooth.qml", orientations: ["horizontal", "vertical"], defaults: {}, shared: "bluetooth" },
    { type: "weather", path: "modules/bar/widgets/Weather.qml", orientations: ["horizontal", "vertical"], defaults: {}, shared: "weatherWidget" },
    { type: "palettes", path: "modules/bar/widgets/Palettes.qml", orientations: ["horizontal", "vertical"], defaults: {} },
    { type: "wellbeing", path: "modules/bar/widgets/Wellbeing.qml", orientations: ["horizontal", "vertical"], defaults: {} },
    { type: "cleanup", path: "modules/bar/widgets/Cleanup.qml", orientations: ["horizontal", "vertical"], defaults: {} },
    { type: "assistant", path: "modules/bar/widgets/Assistant.qml", orientations: ["horizontal", "vertical"], defaults: {} },
    { type: "timer", path: "modules/bar/widgets/Timer.qml", orientations: ["horizontal", "vertical"], defaults: {} },
    { type: "media", path: "modules/bar/widgets/Media.qml", orientations: ["horizontal", "vertical"], defaults: { maxWidth: 260 }, limits: { maxWidth: [60, 1200] }, size: "maxWidth" }
];

// Options that were per widget in configuration version 1 and are shared
// since version 2: type -> [group, keys].
const LIFTED = {
    clock: ["clock", ["format"]],
    workspaces: ["workspaces", ["minimum", "scroll"]],
    performance: ["performance", ["cpu", "memory", "gpu"]],
    audio: ["audio", ["output", "input", "percent", "step"]],
    network: ["networkWidget", ["vpn"]],
    bluetooth: ["bluetooth", ["count"]],
    weather: ["weatherWidget", ["temperature"]],
    screenshot: ["screenshotWidget", ["fullScreen", "delay"]],
    "keyboard-layout": ["keyboard", ["icon"]],
    "open-apps": ["openApps", ["thisMonitor", "grouped", "middleClose", "iconSize"]],
    "app-menu": ["favorites", ["apps", "icons"]]
};

const EDGES = ["top", "bottom", "left", "right"];
const SECTIONS = ["start", "center", "end"];
const ORIENTATIONS = ["horizontal", "vertical"];
const DEV_TYPE = "dev";

function typeOf(value) {
    if (value === null)
        return "null";
    if (Array.isArray(value))
        return "array";
    return typeof value;
}

function clone(value) {
    return JSON.parse(JSON.stringify(value));
}

function edgeOrientation(edge) {
    return edge === "left" || edge === "right" ? "vertical" : "horizontal";
}

// "" when the registry entry is valid, otherwise the reason.
function validateType(entry) {
    if (typeOf(entry) !== "object")
        return "widget entry must be an object";
    if (typeof entry.type !== "string" || !/^[a-z][a-z0-9-]*$/.test(entry.type))
        return `invalid widget type "${entry.type}"`;
    if (!Modules.isSafePath(entry.path))
        return `widget "${entry.type}": invalid path "${entry.path}"`;
    if (typeOf(entry.orientations) !== "array" || entry.orientations.length === 0
            || !entry.orientations.every(o => ORIENTATIONS.includes(o)))
        return `widget "${entry.type}": invalid orientations`;
    if (typeOf(entry.defaults) !== "object")
        return `widget "${entry.type}": defaults must be an object`;
    if (entry.shared !== undefined && (typeof entry.shared !== "string" || !/^[a-zA-Z][a-zA-Z0-9]*$/.test(entry.shared)))
        return `widget "${entry.type}": invalid shared group`;
    if (entry.limits !== undefined && typeOf(entry.limits) !== "object")
        return `widget "${entry.type}": limits must be an object`;
    if (entry.size !== undefined && (typeof entry.defaults[entry.size] !== "number"
            || typeOf(entry.limits?.[entry.size]) !== "array" || entry.limits[entry.size].length !== 2))
        return `widget "${entry.type}": size must name a number setting with limits`;
    return "";
}

// The development widget from MAO_SHELL_DEV_WIDGET: type "dev", both
// orientations, no settings. Returns { entry, error }.
function devWidget(path) {
    if (typeof path !== "string" || path === "")
        return { entry: null, error: "" };
    const entry = { type: DEV_TYPE, path: path, orientations: ORIENTATIONS.slice(), defaults: {} };
    const error = validateType(entry);
    return error === "" ? { entry: entry, error: "" } : { entry: null, error: `ignoring development widget: ${error}` };
}

// Returns { types, errors }: types maps each valid type to its entry.
function buildRegistry(widgets, dev) {
    const types = {};
    const errors = [];
    const all = (typeOf(widgets) === "array" ? widgets : []).concat(dev && dev.entry ? [dev.entry] : []);
    if (dev && dev.error)
        errors.push(dev.error);
    for (const entry of all) {
        const error = validateType(entry);
        if (error !== "") {
            errors.push(error);
            continue;
        }
        if (Object.prototype.hasOwnProperty.call(types, entry.type)) {
            errors.push(`duplicate widget type "${entry.type}"`);
            continue;
        }
        types[entry.type] = clone(entry);
    }
    return { types: types, errors: errors };
}

// Merges user settings over the type's defaults. Unknown keys and values of
// the wrong type are reported and left at their defaults.
function mergeSettings(defaults, user, where, errors) {
    const out = clone(defaults);
    if (user === undefined)
        return out;
    if (typeOf(user) !== "object") {
        errors.push(`${where}.settings: expected object, got ${typeOf(user)}`);
        return out;
    }
    for (const key of Object.keys(user)) {
        if (!Object.prototype.hasOwnProperty.call(defaults, key)) {
            errors.push(`${where}.settings.${key}: unknown setting`);
            continue;
        }
        if (typeOf(user[key]) !== typeOf(defaults[key])) {
            errors.push(`${where}.settings.${key}: expected ${typeOf(defaults[key])}, got ${typeOf(user[key])}`);
            continue;
        }
        out[key] = clone(user[key]);
    }
    return out;
}

// Validates the distribution against the registry.
// Returns { edges, errors }: edges maps each edge to its enabled widgets in
// order, as { type, id, section, settings, path }. Invalid entries are skipped.
function normalize(bars, registry) {
    const edges = { top: [], bottom: [], left: [], right: [] };
    const errors = [];
    const ids = new Set();
    const types = registry && registry.types ? registry.types : {};
    for (const edge of EDGES) {
        const list = typeOf(bars) === "object" && typeOf(bars[edge]) === "object" ? bars[edge].widgets : undefined;
        if (list === undefined)
            continue;
        if (typeOf(list) !== "array") {
            errors.push(`bars.${edge}.widgets: expected array, got ${typeOf(list)}`);
            continue;
        }
        list.forEach((item, index) => {
            const where = `bars.${edge}.widgets[${index}]`;
            if (typeOf(item) !== "object") {
                errors.push(`${where}: expected object, got ${typeOf(item)}`);
                return;
            }
            const type = types[item.type];
            if (!type) {
                errors.push(`${where}: unknown widget type ${JSON.stringify(item.type)}`);
                return;
            }
            if (!type.orientations.includes(edgeOrientation(edge))) {
                errors.push(`${where}: widget "${item.type}" does not support the ${edgeOrientation(edge)} ${edge} bar`);
                return;
            }
            const id = item.id === undefined ? `${edge}-${index}` : item.id;
            if (typeof id !== "string" || id === "") {
                errors.push(`${where}: invalid id ${JSON.stringify(item.id)}`);
                return;
            }
            if (ids.has(id)) {
                errors.push(`${where}: duplicate id "${id}"`);
                return;
            }
            const section = item.section === undefined ? "start" : item.section;
            if (!SECTIONS.includes(section)) {
                errors.push(`${where}: invalid section ${JSON.stringify(item.section)}`);
                return;
            }
            if (item.enabled !== undefined && typeof item.enabled !== "boolean") {
                errors.push(`${where}: enabled must be a boolean`);
                return;
            }
            ids.add(id);
            if (item.enabled === false)
                return;
            edges[edge].push({
                type: item.type,
                id: id,
                section: section,
                settings: mergeSettings(type.defaults, item.settings, where, errors),
                shared: type.shared ?? "",
                path: type.path
            });
        });
    }
    return { edges: edges, errors: errors };
}

// The widgets of one section, in order.
function sectionWidgets(edgeWidgets, section) {
    return (edgeWidgets || []).filter(w => w.section === section);
}

// Configuration migration 1 -> 2 (user configuration object, changed in a
// copy): the LIFTED options of the bars' widgets move to their shared group
// (the first widget's value wins, a value already there is kept), and are
// dropped from the widgets of saved layout profiles.
function liftOptions(user) {
    const out = clone(user);
    const strip = (bars, lift) => {
        if (typeOf(bars) !== "object")
            return;
        for (const edge of EDGES) {
            const list = typeOf(bars[edge]) === "object" ? bars[edge].widgets : undefined;
            if (typeOf(list) !== "array")
                continue;
            for (const item of list) {
                const rule = typeOf(item) === "object" ? LIFTED[item.type] : undefined;
                if (!rule || typeOf(item.settings) !== "object")
                    continue;
                for (const key of rule[1]) {
                    if (!Object.prototype.hasOwnProperty.call(item.settings, key))
                        continue;
                    if (lift) {
                        if (typeOf(out[rule[0]]) !== "object")
                            out[rule[0]] = {};
                        if (!Object.prototype.hasOwnProperty.call(out[rule[0]], key))
                            out[rule[0]][key] = item.settings[key];
                    }
                    delete item.settings[key];
                }
                if (Object.keys(item.settings).length === 0)
                    delete item.settings;
            }
        }
    };
    strip(out.bars, true);
    const profiles = typeOf(out.layouts) === "object" ? out.layouts.profiles : undefined;
    if (typeOf(profiles) === "array")
        profiles.forEach(p => strip(typeOf(p) === "object" ? p.bars : undefined, false));
    return out;
}
