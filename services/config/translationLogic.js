.pragma library

// Pure translation logic for TranslationService: language selection, parsing
// and lookup. No I/O.

// Supported languages; each one is a file translations/<language>.json.
const LANGUAGES = ["es", "en"];

// Used when the system language is not supported, and for missing keys.
const FALLBACK = "es";

// Chooses the language from the setting ("auto" or a supported language) and
// the system's languages in order of preference ("es-Latn-ES", "en", ...).
// Returns { language, error }; error is not empty when the setting is invalid,
// and the system language is used then.
function chooseLanguage(setting, systemLanguages) {
    if (LANGUAGES.includes(setting))
        return { language: setting, error: "" };
    const error = setting === "auto" ? "" : `unsupported language "${String(setting).slice(0, 32)}"`;
    for (const tag of systemLanguages ?? []) {
        const base = String(tag).split(/[-_]/)[0].toLowerCase();
        if (LANGUAGES.includes(base))
            return { language: base, error: error };
    }
    return { language: FALLBACK, error: error };
}

// True when a locale name ("es_ES") belongs to the language.
function localeMatches(localeName, language) {
    return String(localeName).split(/[-_]/)[0].toLowerCase() === language;
}

// Parses a translation file: a flat JSON object of key -> text.
// Returns { ok, strings, errors }. Entries that are not text are left out.
function parse(text) {
    let value;
    try {
        value = JSON.parse(text);
    } catch (e) {
        return { ok: false, strings: {}, errors: [`invalid JSON: ${e.message}`] };
    }
    if (value === null || typeof value !== "object" || Array.isArray(value))
        return { ok: false, strings: {}, errors: ["root must be an object"] };
    const strings = {};
    const errors = [];
    for (const key of Object.keys(value)) {
        if (typeof value[key] === "string")
            strings[key] = value[key];
        else
            errors.push(`"${key}" is not text`);
    }
    return { ok: true, strings: strings, errors: errors };
}

// Looks a key up in each table in order.
// Returns { text, index }: the table it was found in, or the key itself and -1.
function lookup(tables, key) {
    for (let i = 0; i < tables.length; i++) {
        if (Object.prototype.hasOwnProperty.call(tables[i], key))
            return { text: tables[i][key], index: i };
    }
    return { text: key, index: -1 };
}

// Replaces {name} placeholders in one pass, so a value that contains braces is
// never expanded again. Unknown placeholders are kept.
function format(text, params) {
    return text.replace(/\{([A-Za-z][A-Za-z0-9]*)\}/g, (match, name) =>
        params && Object.prototype.hasOwnProperty.call(params, name) ? String(params[name]) : match);
}

// A locale's long date format without its weekday
// ("dddd, d 'de' MMMM 'de' yyyy" -> "d 'de' MMMM 'de' yyyy").
function withoutWeekday(dateFormat) {
    return String(dateFormat).replace(/d{3,4}/, "").replace(/^[\s,.]+|[\s,]+$/g, "");
}
