.pragma library
.import "../weather/weatherLogic.js" as Weather

// Settings catalogue of the settings window (COMPONENT_SPECS.md §34.2): its
// sections, their fields and how each value is checked before ConfigService
// saves it. Pure, so it can be unit tested.
//
// A field is { path, kind, ... }:
//   kind "toggle": a boolean;
//   kind "choice": one of `options` (strings);
//   kind "number": an integer between `min` and `max`;
//   kind "text":   a string of at most `max` characters, checked by `check`
//                  ("coordinates", or none).
// Its texts are the translation keys settings.field.<path>.label and
// .description; a choice's option texts are settings.option.<path>.<value>.
// ConfigService checks the type again; ranges and options are checked here.

const SECTIONS = [
    { id: "language", icon: "language", fields: [
        { path: "language", kind: "choice", options: ["auto", "es", "en"] }
    ] },
    { id: "accessibility", icon: "visibility", fields: [
        { path: "accessibility.reducedMotion", kind: "toggle" },
        { path: "accessibility.highContrast", kind: "toggle" }
    ] },
    { id: "weather", icon: "weather-partly", fields: [
        { path: "weather.enabled", kind: "toggle" },
        { path: "weather.units", kind: "choice", options: ["celsius", "fahrenheit"] },
        { path: "weather.autoLocate", kind: "toggle" },
        { path: "weather.city", kind: "text", max: 100 },
        { path: "weather.coordinates", kind: "text", max: 40, check: "coordinates" }
    ] },
    { id: "system", icon: "battery", fields: [
        { path: "power.alerts", kind: "toggle" },
        { path: "power.lowPercent", kind: "number", min: 5, max: 50 },
        { path: "power.criticalPercent", kind: "number", min: 1, max: 30 }
    ] }
];

function sectionIds() {
    return SECTIONS.map(s => s.id);
}

function section(id) {
    return SECTIONS.find(s => s.id === id) ?? null;
}

function field(path) {
    for (const s of SECTIONS) {
        const f = s.fields.find(x => x.path === path);
        if (f)
            return f;
    }
    return null;
}

function sectionOf(path) {
    return SECTIONS.find(s => s.fields.some(f => f.path === path))?.id ?? "";
}

// Checks a new value of the field at `path`, given the current settings
// `values`. Returns { value, error }: the value to save (text trimmed, a
// number rounded) and "" — or a translation key (settings.error.*) with the
// value unchanged.
function validate(path, value, values) {
    const f = field(path);
    if (f === null)
        return { value: value, error: "settings.error.unknown" };
    if (f.kind === "toggle")
        return typeof value === "boolean" ? { value: value, error: "" } : { value: value, error: "settings.error.type" };
    if (f.kind === "choice")
        return f.options.includes(value) ? { value: value, error: "" } : { value: value, error: "settings.error.option" };
    if (f.kind === "number") {
        const n = typeof value === "string" && value.trim() !== "" ? Number(value) : value;
        if (typeof n !== "number" || !isFinite(n))
            return { value: value, error: "settings.error.number" };
        const rounded = Math.round(n);
        if (rounded < f.min || rounded > f.max)
            return { value: value, error: "settings.error.range" };
        if (path === "power.criticalPercent" && rounded >= Number(values?.power?.lowPercent ?? 15))
            return { value: value, error: "settings.error.criticalAboveLow" };
        if (path === "power.lowPercent" && rounded <= Number(values?.power?.criticalPercent ?? 5))
            return { value: value, error: "settings.error.lowBelowCritical" };
        return { value: rounded, error: "" };
    }
    if (f.kind === "text") {
        if (typeof value !== "string")
            return { value: value, error: "settings.error.type" };
        // eslint-disable-next-line no-control-regex
        const text = value.replace(/[\u0000-\u001f\u007f]+/g, " ").replace(/\s+/g, " ").trim();
        if (text.length > f.max)
            return { value: value, error: "settings.error.tooLong" };
        if (f.check === "coordinates" && text !== "" && Weather.parseCoordinates(text) === null)
            return { value: value, error: "settings.error.coordinates" };
        return { value: text, error: "" };
    }
    return { value: value, error: "settings.error.unknown" };
}

// Lower case without accents, for comparison.
function normalize(text) {
    return String(text ?? "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();
}

// Searches translated entries [{ section, path, label, description, sectionTitle, keywords }]
// (path "" for a whole section; keywords: the option texts): every word of
// `query` must appear in the label, the description, the section title or the
// keywords. Labels that start with the
// query come first; order is kept otherwise. At most `max` results.
function search(entries, query, max) {
    const words = normalize(query).split(/\s+/).filter(w => w !== "");
    if (words.length === 0)
        return [];
    const scored = [];
    entries.forEach((e, i) => {
        const label = normalize(e.label);
        const all = `${label} ${normalize(e.description)} ${normalize(e.sectionTitle)} ${normalize(e.keywords)}`;
        if (!words.every(w => all.includes(w)))
            return;
        scored.push({ entry: e, rank: label.startsWith(words.join(" ")) ? 0 : words.every(w => label.includes(w)) ? 1 : 2, i: i });
    });
    scored.sort((a, b) => a.rank - b.rank || a.i - b.i);
    return scored.slice(0, max ?? 8).map(s => s.entry);
}
