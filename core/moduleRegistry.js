.pragma library

// Registry of mao-shell feature modules and the pure logic around it.
// No I/O and no QML objects, so it can be unit tested.
//
// Each entry is { name, path, kind }:
//   name - identifier used in logs, IPC and `modules.disabled`;
//   path - root QML file, relative to the shell directory;
//   kind - "global" (one instance) or "screen" (one instance per monitor,
//          created inside that monitor's ScreenScope).
// Only files listed here (and the development module) are ever loaded; the
// configuration can disable names but never adds paths.

const MODULES = [
    { name: "assistant", path: "modules/assistant/Assistant.qml", kind: "global" },
    { name: "bar", path: "modules/bar/Bar.qml", kind: "screen" },
    { name: "dashboard", path: "modules/dashboard/Dashboard.qml", kind: "global" },
    { name: "dialogs", path: "modules/dialogs/Dialogs.qml", kind: "global" },
    { name: "displays", path: "modules/displays/DisplayPrompt.qml", kind: "global" },
    { name: "launcher", path: "modules/launcher/Launcher.qml", kind: "global" },
    { name: "lock", path: "modules/lock/Lock.qml", kind: "global" },
    { name: "power-menu", path: "modules/power-menu/PowerMenu.qml", kind: "global" },
    { name: "settings", path: "modules/settings/Settings.qml", kind: "global" },
    { name: "wallpaper", path: "modules/wallpaper/Wallpapers.qml", kind: "global" }
];

const KINDS = ["global", "screen"];
const NAME_PATTERN = /^[a-z][a-z0-9-]*$/;
const PATH_PATTERN = /^[A-Za-z0-9_][A-Za-z0-9_./-]*\.qml$/;
const DEV_NAME = "dev";

// True for a relative .qml path that stays inside the shell directory.
function isSafePath(path) {
    return typeof path === "string" && PATH_PATTERN.test(path) && !path.split("/").includes("..");
}

// "" when the entry is valid, otherwise the reason.
function validateEntry(entry) {
    if (entry === null || typeof entry !== "object")
        return "entry must be an object";
    if (typeof entry.name !== "string" || !NAME_PATTERN.test(entry.name))
        return `invalid name "${entry.name}"`;
    if (!isSafePath(entry.path))
        return `module "${entry.name}": invalid path "${entry.path}"`;
    if (!KINDS.includes(entry.kind))
        return `module "${entry.name}": invalid kind "${entry.kind}"`;
    return "";
}

// The development module from MAO_SHELL_DEV_MODULE and _KIND.
// Returns { entry, error }; entry is null when no development module is set
// or when it is invalid.
function devEntry(path, kind) {
    if (typeof path !== "string" || path === "")
        return { entry: null, error: "" };
    const entry = { name: DEV_NAME, path: path, kind: typeof kind === "string" && kind !== "" ? kind : "global" };
    const error = validateEntry(entry);
    if (error !== "")
        return { entry: null, error: `ignoring development module: ${error}` };
    return { entry: entry, error: "" };
}

// Validates the registry and appends the development entry.
// Returns { entries, errors }; invalid and duplicate entries are left out.
function build(modules, dev) {
    const entries = [];
    const errors = [];
    const names = new Set();
    const all = (Array.isArray(modules) ? modules : []).concat(dev && dev.entry ? [dev.entry] : []);
    if (dev && dev.error)
        errors.push(dev.error);
    for (const entry of all) {
        const error = validateEntry(entry);
        if (error !== "") {
            errors.push(error);
            continue;
        }
        if (names.has(entry.name)) {
            errors.push(`duplicate module name "${entry.name}"`);
            continue;
        }
        names.add(entry.name);
        entries.push({ name: entry.name, path: entry.path, kind: entry.kind });
    }
    return { entries: entries, errors: errors };
}

// Reads `modules.disabled`. Returns { names, errors }: names are the strings
// in the list; errors describe non-string items and names not in entries.
function disabledNames(disabled, entries) {
    const names = [];
    const errors = [];
    const known = new Set((entries || []).map(e => e.name));
    for (const item of Array.isArray(disabled) ? disabled : []) {
        if (typeof item !== "string") {
            errors.push(`modules.disabled: ignoring non-string item ${JSON.stringify(item)}`);
            continue;
        }
        if (!known.has(item))
            errors.push(`modules.disabled: unknown module "${item}"`);
        names.push(item);
    }
    return { names: names, errors: errors };
}

function ofKind(entries, kind) {
    return (entries || []).filter(e => e.kind === kind);
}
