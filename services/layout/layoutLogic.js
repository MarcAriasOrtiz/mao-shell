.pragma library
.import "../config/barSettingsLogic.js" as BarLogic

// Layout profiles (P4-021, COMPONENT_SPECS.md §6.4): saved copies of the four
// bars (visibility and widgets), kept in the configuration as
// `layouts.profiles`, a list of { name, bars }, with `layouts.active` naming
// the one applied last. Pure, so it can be unit tested; every step returns
// new values and never changes its arguments.
//
// A profile is checked in full before it is applied: an invalid one (edited
// by hand, or written by an older version) is listed but never applied.

const EDGES = BarLogic.EDGES;
const VISIBILITY = BarLogic.VISIBILITY;
const MAX_PROFILES = 20;
const MAX_NAME = 40;

function clone(value) {
    return JSON.parse(JSON.stringify(value));
}

// A name as it is kept: control characters and repeated spaces removed,
// trimmed.
function cleanName(name) {
    // eslint-disable-next-line no-control-regex
    return typeof name === "string" ? name.replace(/[\u0000-\u001f\u007f]+/g, " ").replace(/\s+/g, " ").trim() : "";
}

function sameName(a, b) {
    return cleanName(a).toLocaleLowerCase() === cleanName(b).toLocaleLowerCase();
}

// The saved list as a plain array of { name, bars } with string names;
// anything else is left out.
function profilesOf(value) {
    const items = BarLogic.asList(value) ?? [];
    return items.filter(p => p !== null && typeof p === "object" && typeof p.name === "string" && cleanName(p.name) !== "")
        .map(p => ({ name: cleanName(p.name), bars: p.bars }));
}

function find(profiles, name) {
    return profiles.findIndex(p => sameName(p.name, name));
}

// "" when `name` can name a new profile (or a renamed one, other than
// `except`), otherwise a translation key.
function nameError(profiles, name, except) {
    const clean = cleanName(name);
    if (clean === "")
        return "layout.error.noName";
    if (clean.length > MAX_NAME)
        return "layout.error.longName";
    const i = find(profiles, clean);
    if (i >= 0 && !(typeof except === "string" && sameName(profiles[i].name, except)))
        return "layout.error.exists";
    return "";
}

// The bars as a profile keeps them: each edge's visibility and widget list
// (ids written out, in the editor's order).
function snapshot(bars) {
    const out = {};
    for (const edge of EDGES) {
        const visibility = bars?.[edge]?.visibility;
        out[edge] = {
            visibility: VISIBILITY.includes(visibility) ? visibility : "always",
            widgets: BarLogic.ordered(BarLogic.withIds(BarLogic.rawList(bars, edge), edge))
        };
    }
    return out;
}

// "" when a profile's bars can be applied as they are, otherwise
// "layout.error.invalid".
function barsError(bars) {
    if (bars === null || typeof bars !== "object" || Array.isArray(bars))
        return "layout.error.invalid";
    for (const edge of EDGES) {
        const bar = bars[edge];
        if (bar === null || typeof bar !== "object" || !VISIBILITY.includes(bar.visibility))
            return "layout.error.invalid";
        if (BarLogic.check(bars, edge, bar.widgets).error !== "")
            return "layout.error.invalid";
    }
    return "";
}

// Whether two bar configurations show the same layout.
function same(a, b) {
    return JSON.stringify(snapshot(a)) === JSON.stringify(snapshot(b));
}

// The list for the interface: [{ name, valid, active, current }]; `current`
// when it is what the bars show now.
function entries(profiles, active, bars) {
    return profilesOf(profiles).map(p => ({
        name: p.name,
        valid: barsError(p.bars) === "",
        active: sameName(p.name, active ?? ""),
        current: barsError(p.bars) === "" && same(p.bars, bars)
    }));
}

// Every step returns { profiles, error }: the new list, or null and a
// translation key.
function fail(error) {
    return { profiles: null, error: error };
}

// Saves the bars as a new profile at the end.
function save(profiles, name, bars) {
    const list = profilesOf(profiles);
    if (list.length >= MAX_PROFILES)
        return fail("layout.error.tooMany");
    const error = nameError(list, name, null);
    if (error !== "")
        return fail(error);
    return { profiles: list.concat([{ name: cleanName(name), bars: snapshot(bars) }]), error: "" };
}

// Replaces a profile's bars with these.
function update(profiles, name, bars) {
    const list = profilesOf(profiles);
    const i = find(list, name);
    if (i < 0)
        return fail("layout.error.notFound");
    list[i] = { name: list[i].name, bars: snapshot(bars) };
    return { profiles: list, error: "" };
}

function rename(profiles, name, newName) {
    const list = profilesOf(profiles);
    const i = find(list, name);
    if (i < 0)
        return fail("layout.error.notFound");
    const error = nameError(list, newName, list[i].name);
    if (error !== "")
        return fail(error);
    list[i] = { name: cleanName(newName), bars: list[i].bars };
    return { profiles: list, error: "" };
}

// A free name for a copy: "<name> 2", "<name> 3"...
function copyName(profiles, name) {
    const base = cleanName(name).slice(0, MAX_NAME - 4);
    for (let n = 2; ; n++) {
        const candidate = `${base} ${n}`;
        if (find(profiles, candidate) < 0)
            return candidate;
    }
}

// Copies a profile right after it.
function duplicate(profiles, name) {
    const list = profilesOf(profiles);
    const i = find(list, name);
    if (i < 0)
        return fail("layout.error.notFound");
    if (list.length >= MAX_PROFILES)
        return fail("layout.error.tooMany");
    list.splice(i + 1, 0, { name: copyName(list, list[i].name), bars: clone(list[i].bars) });
    return { profiles: list, error: "" };
}

function remove(profiles, name) {
    const list = profilesOf(profiles);
    const i = find(list, name);
    return i < 0 ? fail("layout.error.notFound") : { profiles: list.filter((_, j) => j !== i), error: "" };
}

// The bars to apply for a profile: { bars, name, error }; never an invalid one.
function applied(profiles, name) {
    const list = profilesOf(profiles);
    const i = find(list, name);
    if (i < 0)
        return { bars: null, name: "", error: "layout.error.notFound" };
    const error = barsError(list[i].bars);
    return error !== "" ? { bars: null, name: "", error: error } : { bars: snapshot(list[i].bars), name: list[i].name, error: "" };
}
