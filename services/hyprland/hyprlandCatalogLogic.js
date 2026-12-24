.pragma library
.import "hyprlandOptionLogic.js" as Options
.import "hyprlandImportLogic.js" as Import

// Every option Hyprland lists (P5-031 step 6), for the advanced list in
// Settings: found by category or words, shown and edited as text by the kind
// `getoption` gives it. Pure, so it can be unit tested.
//
// A catalogue entry: { name, category, description (Hyprland's, in English),
// min, max (null for none), choices: [{ value, text }] (an "int" with named
// values), color (an "int" that is a colour), blocked
// (hyprlandOptionLogic.blocked) }.

function parseCatalog(text) {
    let list;
    try {
        list = JSON.parse(text);
    } catch (e) {
        return null;
    }
    if (!Array.isArray(list))
        return null;
    const out = [];
    for (const o of list) {
        if (typeof o?.name !== "string" || Options.blocked(o.name) === "name")
            continue;
        const limit = n => typeof n === "number" && isFinite(n) ? n : null;
        const choices = [];
        (Array.isArray(o.map) ? o.map : []).forEach(pair => Object.keys(pair ?? {}).forEach(k => {
            if (Number.isInteger(pair[k]))
                choices.push({ value: pair[k], text: k.replace(/_/g, " ") });
        }));
        choices.sort((a, b) => a.value - b.value);
        out.push({ name: o.name, category: o.name.split(":")[0], description: typeof o.description === "string" ? o.description : "",
            min: limit(o.min), max: limit(o.max), choices: choices, color: /^([0-9a-f]{8}|-1)$/.test(typeof o.default === "string" ? o.default : ""),
            blocked: Options.blocked(o.name) });
    }
    return out;
}

function categories(catalog) {
    return Array.from(new Set((catalog ?? []).map(o => o.category))).sort();
}

// The entries of `category` ("" for all), or, with words, those of any
// category whose name or description has them all, names first.
function find(catalog, category, words) {
    const plain = t => t.toLowerCase().replace(/[_:.-]+/g, " ");
    const wanted = plain(words).split(/\s+/).filter(w => w !== "");
    if (wanted.length === 0)
        return catalog.filter(o => category === "" || o.category === category);
    const has = text => wanted.every(w => text.includes(w));
    const byName = catalog.filter(o => has(plain(o.name)));
    return byName.concat(catalog.filter(o => !byName.includes(o) && has(plain(`${o.name} ${o.description}`))));
}

// How an option is edited: "toggle", "choice" or "text".
function control(entry, kind) {
    return kind === "bool" ? "toggle" : kind === "int" && entry.choices.length > 0 ? "choice" : "text";
}

function number(n) {
    return String(Number(n.toFixed(6)));
}

// The value as the text field shows it.
function shownText(entry, kind, value) {
    if (value === undefined || value === null || value === "[[EMPTY]]")
        return "";
    if (kind === "int" && entry.color && typeof value === "number" && value >= 0)
        return value.toString(16).padStart(8, "0");
    if (kind === "css") {
        const sides = String(value).trim().split(/\s+/);
        return sides.every(n => n === sides[0]) ? sides[0] : sides.join(" ");
    }
    if (kind === "gradient")
        return String(value).replace(/ 0deg$/, "");
    if (kind === "vec2")
        return [value[0], value[1]].map(number).join(" ");
    return typeof value === "number" ? number(value) : String(value);
}

// What the user wrote as the option's value: { value, error (a translation
// key or "") }.
function parseText(entry, kind, text) {
    const t = String(text ?? "").trim();
    const wrong = key => ({ value: undefined, error: key });
    // Colours can also be written as they are shown: "aarrggbb".
    const colors = t.toLowerCase().replace(/(^|\s)([0-9a-f]{8})(?=\s|$)/g, "$10x$2");
    let value;
    switch (kind) {
    case "int":
    case "float": {
        if (entry.color && kind === "int" && t !== "-1") {
            value = Import.color(colors);
            return value === null ? wrong("settings.hyprlandAdvanced.error.color") : { value: value, error: "" };
        }
        value = t === "" ? NaN : Number(t.replace(",", "."));
        if (!isFinite(value) || (kind === "int" && !Number.isInteger(value)))
            return wrong("settings.error.number");
        if ((entry.min !== null && value < entry.min) || (entry.max !== null && value > entry.max))
            return wrong("settings.error.range");
        break;
    }
    case "gradient":
        value = Import.importValue("gradient", colors);
        if (value === null)
            return wrong("settings.hyprlandAdvanced.error.color");
        break;
    case "vec2":
        value = t.split(/[\s;]+|,\s+/).filter(n => n !== "").map(n => Number(n.replace(",", ".")));
        break;
    default:
        value = t;
    }
    return Options.luaValue(kind, value) === null ? wrong("settings.error.type") : { value: value, error: "" };
}

// Whether Hyprland refused `name`: `refused` has mao-shell's names or its Lua
// ones ("decoration.blur.size").
function wasRefused(refused, name) {
    return (refused ?? []).some(r => Import.canonical(r) === Import.canonical(name));
}
