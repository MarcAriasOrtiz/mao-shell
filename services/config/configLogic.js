.pragma library

// Pure configuration logic for ConfigService: parsing, validation against the
// defaults, merging, migration and updates. No I/O; every function receives
// its data as arguments and returns new objects.
//
// The defaults act as the schema: a user value is valid when its type matches
// the type of the default at the same path. Objects are merged recursively.

function typeOf(value) {
    if (value === null)
        return "null";
    if (Array.isArray(value))
        return "array";
    return typeof value;
}

function clone(value) {
    return value === undefined ? undefined : JSON.parse(JSON.stringify(value));
}

// Parses a configuration file's text. The root must be a JSON object.
function parse(text) {
    let value;
    try {
        value = JSON.parse(text);
    } catch (e) {
        return { ok: false, value: null, error: `invalid JSON: ${e.message}` };
    }
    if (typeOf(value) !== "object")
        return { ok: false, value: null, error: `root must be an object, got ${typeOf(value)}` };
    return { ok: true, value: value, error: "" };
}

// Merges user overrides into the defaults.
// Returns { values, errors, unknown }:
//   values  - defaults with every valid user value applied ("version" always
//             comes from the defaults);
//   errors  - "path: reason" for user values rejected because of their type;
//   unknown - paths present in the user object but not in the defaults.
function merge(defaults, user) {
    const errors = [];
    const unknown = [];

    function walk(def, usr, prefix) {
        const out = {};
        for (const key of Object.keys(def)) {
            const path = prefix ? `${prefix}.${key}` : key;
            const defValue = def[key];
            if (!prefix && key === "version") {
                out[key] = defValue;
                continue;
            }
            if (usr === null || !Object.prototype.hasOwnProperty.call(usr, key)) {
                out[key] = clone(defValue);
                continue;
            }
            const usrValue = usr[key];
            const expected = typeOf(defValue);
            const actual = typeOf(usrValue);
            if (expected !== actual) {
                errors.push(`${path}: expected ${expected}, got ${actual}`);
                out[key] = clone(defValue);
            } else if (expected === "object") {
                out[key] = walk(defValue, usrValue, path);
            } else {
                out[key] = clone(usrValue);
            }
        }
        if (usr !== null) {
            for (const key of Object.keys(usr)) {
                if (!prefix && key === "version")
                    continue;
                if (!Object.prototype.hasOwnProperty.call(def, key))
                    unknown.push(prefix ? `${prefix}.${key}` : key);
            }
        }
        return out;
    }

    const values = walk(defaults, typeOf(user) === "object" ? user : null, "");
    return { values: values, errors: errors, unknown: unknown };
}

// Brings a user object up to currentVersion.
// migrations maps a version to a function that converts an object of that
// version to the next one: { 1: user => { ...; return user; } }.
// A missing "version" is treated as currentVersion (a hand-written file).
// Returns { ok, user, from, applied, error }. A file from a newer version is
// not migrated (ok: false) so it is never overwritten with an older format.
function migrate(user, currentVersion, migrations) {
    const from = typeOf(user.version) === "number" ? user.version : currentVersion;
    if (from > currentVersion)
        return { ok: false, user: user, from: from, applied: [], error: `config version ${from} is newer than supported version ${currentVersion}` };
    let out = clone(user);
    const applied = [];
    for (let v = from; v < currentVersion; v++) {
        const step = migrations[v];
        if (typeof step !== "function")
            return { ok: false, user: user, from: from, applied: applied, error: `no migration from version ${v}` };
        out = step(out);
        out.version = v + 1;
        applied.push(`${v}->${v + 1}`);
    }
    out.version = currentVersion;
    return { ok: true, user: out, from: from, applied: applied, error: "" };
}

// Reads a dotted path ("accessibility.reducedMotion"). Returns undefined when
// any segment is missing.
function getPath(obj, path) {
    let cur = obj;
    for (const key of path.split(".")) {
        if (typeOf(cur) !== "object" || !Object.prototype.hasOwnProperty.call(cur, key))
            return undefined;
        cur = cur[key];
    }
    return cur;
}

// Returns a copy of user with path set to value, after checking that the path
// is a setting defined in the defaults and that the value has its type.
// Only leaf settings can be set; "version" cannot.
// Returns { ok, user, error }.
function setPath(user, defaults, currentVersion, path, value) {
    if (typeof path !== "string" || path.length === 0 || path === "version")
        return { ok: false, user: user, error: `invalid setting path "${path}"` };
    const defValue = getPath(defaults, path);
    if (defValue === undefined)
        return { ok: false, user: user, error: `unknown setting "${path}"` };
    const expected = typeOf(defValue);
    if (expected === "object")
        return { ok: false, user: user, error: `"${path}" is a group, set its settings individually` };
    const actual = typeOf(value);
    if (expected !== actual)
        return { ok: false, user: user, error: `"${path}" expects ${expected}, got ${actual}` };

    const out = typeOf(user) === "object" ? clone(user) : {};
    const keys = path.split(".");
    let cur = out;
    for (let i = 0; i < keys.length - 1; i++) {
        if (typeOf(cur[keys[i]]) !== "object")
            cur[keys[i]] = {};
        cur = cur[keys[i]];
    }
    cur[keys[keys.length - 1]] = clone(value);
    out.version = currentVersion;
    return { ok: true, user: out, error: "" };
}

// Serializes a user object for writing: stable two-space indentation and a
// trailing newline.
function serialize(user) {
    return JSON.stringify(user, null, 2) + "\n";
}

// Configuration migration 2 -> 3 (P5-026, a copy): the General Dashboard's
// `dashboard.tiles` and `dashboard.header` move into its General page,
// `dashboard.pages` [{ id: "general", tiles, header }]; the dashboard fills
// in the other built-in pages. Pages already there are kept as they are.
function dashboardPages(user) {
    const out = clone(user);
    const dash = out.dashboard;
    if (typeOf(dash) !== "object" || (!("tiles" in dash) && !("header" in dash)))
        return out;
    if (typeOf(dash.pages) !== "array") {
        const general = { id: "general" };
        if (typeOf(dash.tiles) === "array")
            general.tiles = dash.tiles;
        if (typeOf(dash.header) === "boolean")
            general.header = dash.header;
        dash.pages = [general];
    }
    delete dash.tiles;
    delete dash.header;
    return out;
}
