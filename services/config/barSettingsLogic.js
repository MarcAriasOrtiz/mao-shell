.pragma library
.import "../../core/widgetRegistry.js" as Registry

// Bar and widget settings (P4-028, COMPONENT_SPECS.md §9, §34.2): checks a
// bar's widget list before ConfigService saves it, and the editing steps of
// the settings window. Pure, so it can be unit tested. Every step takes the
// current `bars` configuration and returns a new list, never changing its
// arguments.
//
// The editor shows a bar's widgets by section (start, center, end), in list
// order inside each one; a list it saves is in that order. Moving a widget up
// past the first of its section puts it at the end of the previous section,
// and moving it down past the last at the start of the next one.

const EDGES = Registry.EDGES;
const SECTIONS = Registry.SECTIONS;
const VISIBILITY = ["always", "autohide", "hidden"];
const MAX_WIDGETS = 40;

// The built-in types only: the development widget is never offered or kept.
const REGISTRY = Registry.buildRegistry(Registry.WIDGETS, null);

// Array.prototype.flatMap is missing in QML's JavaScript engine.
function flatMap(items, fn) {
    return [].concat(...items.map(fn));
}

function clone(value) {
    return JSON.parse(JSON.stringify(value));
}

// A list as a plain array (also list objects from typed QML arguments), or null.
function asList(value) {
    if (Array.isArray(value))
        return value;
    return value !== null && typeof value === "object" && typeof value.length === "number" ? Array.from(value) : null;
}

function rawList(bars, edge) {
    return asList(bars?.[edge]?.widgets) ?? [];
}

// The types that fit a bar, in registry order.
function typesFor(edge) {
    const orientation = Registry.edgeOrientation(edge);
    return Registry.WIDGETS.filter(w => w.orientations.includes(orientation)).map(w => w.type);
}

// A bar's list with every id written out (the default "<edge>-<index>" of
// the current order), so ids stay the same when the editor reorders it.
function withIds(list, edge) {
    return list.map((item, index) => item !== null && typeof item === "object" && item.id === undefined
        ? Object.assign(clone(item), { id: `${edge}-${index}` }) : clone(item));
}

function sectionOf(item) {
    return SECTIONS.includes(item?.section) ? item.section : "start";
}

// The list in the editor's order: by section, list order inside each.
function ordered(list) {
    return flatMap(SECTIONS, s => list.filter(item => sectionOf(item) === s));
}

// The editor's rows for a bar: [{ id, type, section, enabled, settings,
// options }], in the editor's order. `settings` are the type's defaults with
// the saved values over them; `options` lists the type's settings as
// { key, kind ("toggle", "number", "text"), min, max } (max length for text).
function entries(bars, edge) {
    return ordered(withIds(rawList(bars, edge), edge)).filter(item => item !== null && typeof item === "object").map(item => {
        const type = REGISTRY.types[item.type];
        const errors = [];
        return {
            id: String(item.id),
            type: String(item.type),
            section: sectionOf(item),
            enabled: item.enabled !== false,
            known: type !== undefined,
            settings: type ? Registry.mergeSettings(type.defaults, item.settings, "", errors) : {},
            options: type ? optionsOf(type) : []
        };
    });
}

function optionsOf(type) {
    return Object.keys(type.defaults).map(key => {
        const value = type.defaults[key];
        const limit = type.limits?.[key];
        if (typeof value === "boolean")
            return { key: key, kind: "toggle" };
        if (typeof value === "number")
            return { key: key, kind: "number", min: Array.isArray(limit) ? limit[0] : 0, max: Array.isArray(limit) ? limit[1] : 9999 };
        // A list of application ids (desktop entries), up to `limit` of them.
        if (Array.isArray(value))
            return { key: key, kind: "apps", max: typeof limit === "number" ? limit : 12 };
        return { key: key, kind: "text", max: typeof limit === "number" ? limit : 100 };
    });
}

// Checks a bar's new widget list against the registry and the other bars.
// Returns { value, error }: the list to save, or a translation key
// (settings.error.*).
function check(bars, edge, value) {
    const items = asList(value);
    if (!EDGES.includes(edge) || items === null || items.length > MAX_WIDGETS)
        return { value: value, error: "settings.error.type" };
    const list = withIds(items, edge);
    for (const item of list) {
        const type = item !== null && typeof item === "object" ? REGISTRY.types[item.type] : undefined;
        if (type === undefined)
            return { value: value, error: "settings.error.widget" };
        if (!type.orientations.includes(Registry.edgeOrientation(edge)))
            return { value: value, error: "settings.error.widgetBar" };
        for (const key of Object.keys(item.settings ?? {})) {
            if (optionError(type, key, item.settings[key]) !== "")
                return { value: value, error: "settings.error.widgetOption" };
        }
    }
    const others = flatMap(EDGES.filter(e => e !== edge), e => withIds(rawList(bars, e), e)).map(item => item?.id);
    if (list.some(item => others.includes(item.id)))
        return { value: value, error: "settings.error.widgetId" };
    const result = Registry.normalize({ [edge]: { widgets: list } }, REGISTRY);
    if (result.errors.length > 0)
        return { value: value, error: "settings.error.widget" };
    return { value: list, error: "" };
}

// "" when `value` is valid for the setting `key` of a registry type,
// otherwise a translation key.
function optionError(type, key, value) {
    const option = optionsOf(type).find(o => o.key === key);
    if (option === undefined)
        return "settings.error.unknown";
    if (option.kind === "toggle")
        return typeof value === "boolean" ? "" : "settings.error.type";
    if (option.kind === "number") {
        if (typeof value !== "number" || !Number.isInteger(value))
            return "settings.error.number";
        return value < option.min || value > option.max ? "settings.error.range" : "";
    }
    if (option.kind === "apps") {
        if (!Array.isArray(value) || !value.every(id => typeof id === "string" && id.trim() !== "" && id.length <= 200))
            return "settings.error.type";
        if (new Set(value).size !== value.length)
            return "settings.error.duplicate";
        return value.length > option.max ? "settings.error.tooMany" : "";
    }
    if (typeof value !== "string" || value.trim() === "")
        return "settings.error.type";
    return value.length > option.max ? "settings.error.tooLong" : "";
}

// An id not used on any bar: the type's name, then "<type>-2", "<type>-3"...
function freeId(bars, type) {
    const used = flatMap(EDGES, e => withIds(rawList(bars, e), e)).map(item => item?.id);
    for (let n = 1; ; n++) {
        const id = n === 1 ? type : `${type}-${n}`;
        if (!used.includes(id))
            return id;
    }
}

// Every step returns { list, error }: the bar's new list, or null and a
// translation key.
function fail(error) {
    return { list: null, error: error };
}

function find(list, id) {
    return list.findIndex(item => item?.id === id);
}

// Adds a widget of `type` at the end of the bar.
function add(bars, edge, type) {
    if (!typesFor(edge).includes(type))
        return fail(REGISTRY.types[type] ? "settings.error.widgetBar" : "settings.error.widget");
    const list = ordered(withIds(rawList(bars, edge), edge));
    return { list: list.concat([{ type: type, id: freeId(bars, type), section: "end" }]), error: "" };
}

function remove(bars, edge, id) {
    const list = ordered(withIds(rawList(bars, edge), edge));
    const i = find(list, id);
    return i < 0 ? fail("settings.error.widget") : { list: list.filter((_, j) => j !== i), error: "" };
}

// Moves a widget one place up (step -1) or down (1); see the header.
function move(bars, edge, id, step) {
    const list = ordered(withIds(rawList(bars, edge), edge));
    const i = find(list, id);
    if (i < 0 || (step !== -1 && step !== 1))
        return fail("settings.error.widget");
    const item = list[i];
    const j = i + step;
    if (j >= 0 && j < list.length && sectionOf(list[j]) === sectionOf(item)) {
        list[i] = list[j];
        list[j] = item;
        return { list: list, error: "" };
    }
    const s = SECTIONS.indexOf(sectionOf(item)) + step;
    if (s < 0 || s >= SECTIONS.length)
        return { list: list, error: "" };
    item.section = SECTIONS[s];
    return { list: ordered(step < 0 ? list : [item].concat(list.filter((_, k) => k !== i))), error: "" };
}

// Shows or hides a widget without removing it (`enabled`).
function show(bars, edge, id, on) {
    const list = ordered(withIds(rawList(bars, edge), edge));
    const i = find(list, id);
    if (i < 0 || typeof on !== "boolean")
        return fail("settings.error.widget");
    if (on)
        delete list[i].enabled;
    else
        list[i].enabled = false;
    return { list: list, error: "" };
}

// Sets one of a widget's settings; the default value removes it from the list.
function setOption(bars, edge, id, key, value) {
    const list = ordered(withIds(rawList(bars, edge), edge));
    const i = find(list, id);
    const type = i < 0 ? undefined : REGISTRY.types[list[i].type];
    if (type === undefined)
        return fail("settings.error.widget");
    const option = optionsOf(type).find(o => o.key === key);
    let v = value;
    if (option?.kind === "number" && typeof v === "string" && v.trim() !== "")
        v = Number(v);
    if (option?.kind === "number" && typeof v === "number" && isFinite(v))
        v = Math.round(v);
    if (option?.kind === "text" && typeof v === "string")
        v = v.trim();
    const error = optionError(type, key, v);
    if (error !== "")
        return fail(error);
    const settings = Object.assign({}, list[i].settings);
    if (JSON.stringify(v) === JSON.stringify(type.defaults[key]))
        delete settings[key];
    else
        settings[key] = v;
    if (Object.keys(settings).length === 0)
        delete list[i].settings;
    else
        list[i].settings = settings;
    return { list: list, error: "" };
}

// Moves a widget to the end of another bar. Returns { from, to, error }: the
// two new lists, or nulls and a translation key.
function moveToBar(bars, edge, id, toEdge) {
    const list = ordered(withIds(rawList(bars, edge), edge));
    const i = find(list, id);
    if (i < 0 || !EDGES.includes(toEdge) || toEdge === edge)
        return { from: null, to: null, error: "settings.error.widget" };
    if (!typesFor(toEdge).includes(list[i].type))
        return { from: null, to: null, error: "settings.error.widgetBar" };
    const item = Object.assign(list[i], { section: "end" });
    const to = ordered(withIds(rawList(bars, toEdge), toEdge)).concat([item]);
    return { from: list.filter((_, j) => j !== i), to: to, error: "" };
}

// The setting that sets a widget type's length along the bar (edit mode), as
// { key, min, max, step }, or null when it cannot be resized.
function sizeOption(type) {
    const entry = REGISTRY.types[type];
    if (entry?.size === undefined)
        return null;
    const limit = entry.limits[entry.size];
    return { key: entry.size, min: limit[0], max: limit[1], step: 20 };
}

// Places a widget in `section` of `toEdge` (its own bar or another one),
// before the widget `beforeId` of that section, or at its end when `beforeId`
// is not there (drag-and-drop in edit mode). Returns { lists, error }: lists
// maps each changed bar to its new list (one bar, or the two), or null and a
// translation key.
function place(bars, edge, id, toEdge, section, beforeId) {
    const list = ordered(withIds(rawList(bars, edge), edge));
    const i = find(list, id);
    if (i < 0 || !EDGES.includes(toEdge) || !SECTIONS.includes(section))
        return { lists: null, error: "settings.error.widget" };
    const item = list[i];
    if (!typesFor(toEdge).includes(item.type))
        return { lists: null, error: "settings.error.widgetBar" };
    const from = list.filter((_, j) => j !== i);
    const target = toEdge === edge ? from : ordered(withIds(rawList(bars, toEdge), toEdge));
    item.section = section;
    const to = flatMap(SECTIONS, s => {
        const part = target.filter(w => sectionOf(w) === s);
        if (s === section) {
            const at = part.findIndex(w => w?.id === beforeId);
            part.splice(at < 0 ? part.length : at, 0, item);
        }
        return part;
    });
    return { lists: toEdge === edge ? { [edge]: to } : { [edge]: from, [toEdge]: to }, error: "" };
}

// Puts a removed widget (its list entry) back at `index` of the bar's list in
// the editor's order (undo). Refused when its id is in use again or its type
// does not fit the bar.
function reinsert(bars, edge, item, index) {
    if (item === null || typeof item !== "object" || !typesFor(edge).includes(item.type) || !Number.isInteger(index) || index < 0)
        return fail("settings.error.widget");
    const used = flatMap(EDGES, e => withIds(rawList(bars, e), e)).map(w => w?.id);
    if (used.includes(item.id))
        return fail("settings.error.widgetId");
    const list = ordered(withIds(rawList(bars, edge), edge));
    list.splice(Math.min(index, list.length), 0, clone(item));
    return { list: ordered(list), error: "" };
}

// The shown widgets of every bar in edit mode's selection order (Tab):
// [{ edge, id, type }], bar by bar (top, bottom, left, right), each in the
// editor's order.
function selectionOrder(bars) {
    return flatMap(EDGES, edge => ordered(withIds(rawList(bars, edge), edge))
        .filter(item => item !== null && typeof item === "object" && item.enabled !== false && REGISTRY.types[item.type] !== undefined)
        .map(item => ({ edge: edge, id: String(item.id), type: String(item.type) })));
}

// A widget's list entry and its index in the editor's order, for undo:
// { item, index }, or null.
function itemAt(bars, edge, id) {
    const list = ordered(withIds(rawList(bars, edge), edge));
    const i = find(list, id);
    return i < 0 ? null : { item: list[i], index: i };
}
