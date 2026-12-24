.pragma library

// Pure logic for ApplicationService: search, ordering, usage counts and
// terminal commands.

const USAGE_VERSION = 1;
const MAX_USAGE_ENTRIES = 500;
const MAX_COUNT = 1000000;
const MAX_QUERY = 256;
const ID_PATTERN = /^[^\u0000-\u001f\/]{1,256}$/;

// Terminals looked up in this order, and how each takes a command: the
// arguments placed between the terminal and the command. Mao-Term, the
// reference terminal (P5-035), first.
const TERMINALS = ["mao-term", "xdg-terminal-exec", "kitty", "foot", "alacritty", "ghostty", "wezterm", "konsole", "gnome-terminal", "xterm"];
const TERMINAL_ARGS = { "xdg-terminal-exec": [], "foot": [], "wezterm": ["start", "--"], "gnome-terminal": ["--"] };

function isId(id) {
    return typeof id === "string" && ID_PATTERN.test(id);
}

// Lower case, without ".desktop" nor a reverse-domain prefix
// ("org.mozilla.firefox.desktop" -> "firefox").
function appKey(id) {
    const key = String(id ?? "").trim().toLowerCase().replace(/\.desktop$/, "");
    return key.slice(key.lastIndexOf(".") + 1);
}

// Whether the application of desktop entry `id` has a window open. `windows`:
// [{ appId, entryId }], entryId being the desktop entry found for the
// window's appId ("" without one). The same entry, or the same appKey.
function isOpen(id, windows) {
    const wanted = String(id ?? "").replace(/\.desktop$/, "");
    if (wanted === "")
        return false;
    return (windows ?? []).some(w => (w?.entryId ?? "") !== "" && String(w.entryId).replace(/\.desktop$/, "") === wanted
        || appKey(w?.appId) !== "" && appKey(w?.appId) === appKey(wanted));
}

// Lower case without accents, for comparison.
function normalize(text) {
    return String(text ?? "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();
}

// Plain copy of a DesktopEntry.
function snapshot(entry) {
    const text = value => String(value ?? "");
    const description = text(entry.comment) !== "" ? text(entry.comment) : text(entry.genericName);
    return {
        id: text(entry.id),
        name: text(entry.name),
        description: description,
        icon: text(entry.icon),
        terminal: entry.runInTerminal === true,
        settings: Array.from(entry.categories ?? []).includes("Settings"),
        match: {
            name: normalize(entry.name),
            extra: normalize([text(entry.genericName)].concat(Array.from(entry.keywords ?? [])).join(" ")),
            description: normalize(entry.comment)
        }
    };
}

// Sorted by usage count, then last use, then name.
function sortByUsage(apps, usage) {
    const used = id => Object.prototype.hasOwnProperty.call(usage, id) ? usage[id] : { count: 0, last: 0 };
    return apps.slice().sort((a, b) => used(b.id).count - used(a.id).count
        || used(b.id).last - used(a.id).last
        || a.match.name.localeCompare(b.match.name)
        || a.id.localeCompare(b.id));
}

// Application ids by when they were last launched, newest first.
function recentIds(usage) {
    const u = usage ?? {};
    return Object.keys(u).filter(id => (u[id]?.last ?? 0) > 0).sort((a, b) => u[b].last - u[a].last || a.localeCompare(b));
}

// Settings applications (desktop category "Settings"), by name.
function settingsApps(apps) {
    return apps.filter(a => a.settings).sort((a, b) => a.match.name.localeCompare(b.match.name) || a.id.localeCompare(b.id));
}

// How well one word matches: 0 is best, -1 is no match.
function wordRank(match, word) {
    if (match.name.startsWith(word))
        return 0;
    if (match.name.split(/[^\p{L}\p{N}]+/u).some(part => part.startsWith(word)))
        return 1;
    if (match.name.includes(word))
        return 2;
    if (match.extra.includes(word))
        return 3;
    return match.description.includes(word) ? 4 : -1;
}

// Applications matching every word of the query, best match first; equal
// matches keep the order of `apps`. An empty query returns them all.
function search(apps, query) {
    const words = normalize(String(query ?? "").slice(0, MAX_QUERY)).split(/\s+/).filter(w => w !== "");
    if (words.length === 0)
        return apps;
    const found = [];
    for (const app of apps) {
        let rank = 0;
        for (const word of words) {
            const r = wordRank(app.match, word);
            if (r < 0) {
                rank = -1;
                break;
            }
            rank += r;
        }
        if (rank >= 0)
            found.push({ app: app, rank: rank });
    }
    // Array.sort is stable.
    return found.sort((a, b) => a.rank - b.rank).map(f => f.app);
}

// Reads the usage file. Returns { ok, usage }; invalid entries are dropped.
function parseUsage(text) {
    let data;
    try {
        data = JSON.parse(text);
    } catch (e) {
        return { ok: false, usage: {} };
    }
    if (data === null || typeof data !== "object" || data.version !== USAGE_VERSION
            || data.apps === null || typeof data.apps !== "object" || Array.isArray(data.apps))
        return { ok: false, usage: {} };
    const usage = {};
    for (const id of Object.keys(data.apps)) {
        const e = data.apps[id];
        if (!isId(id) || id === "__proto__" || e === null || typeof e !== "object")
            continue;
        if (!Number.isInteger(e.count) || e.count < 1 || e.count > MAX_COUNT || !Number.isFinite(e.last) || e.last < 0)
            continue;
        usage[id] = { count: e.count, last: e.last };
    }
    return { ok: true, usage: bounded(usage) };
}

// Keeps the most recently used entries.
function bounded(usage) {
    const ids = Object.keys(usage);
    if (ids.length <= MAX_USAGE_ENTRIES)
        return usage;
    const out = {};
    for (const id of ids.sort((a, b) => usage[b].last - usage[a].last).slice(0, MAX_USAGE_ENTRIES))
        out[id] = usage[id];
    return out;
}

function recordUse(usage, id, now) {
    const old = Object.prototype.hasOwnProperty.call(usage, id) ? usage[id].count : 0;
    const next = Object.assign({}, usage);
    next[id] = { count: Math.min(MAX_COUNT, old + 1), last: now };
    return bounded(next);
}

function serializeUsage(usage) {
    return JSON.stringify({ version: USAGE_VERSION, apps: usage });
}

// Terminals to look for: the configured one alone, or $TERMINAL and the known
// ones. Only bare program names or absolute paths are accepted.
// `home` adds ~/.local/bin/mao-term, which the session's PATH may not have.
function terminalCandidates(setting, env, home) {
    const valid = t => typeof t === "string" && /^(\/[^\s]+|[A-Za-z0-9._+-]+)$/.test(t) && !t.startsWith("-") && !t.split("/").includes("..");
    if (setting !== "auto")
        return valid(setting) ? [setting] : [];
    const own = `${home ?? ""}/.local/bin/mao-term`;
    const all = (valid(env) ? [env] : []).concat(TERMINALS.slice(0, 1), valid(own) && own.startsWith("/") && home ? [own] : [], TERMINALS.slice(1));
    return all.filter((t, i) => all.indexOf(t) === i);
}

// Prints the first of its arguments that is installed. An older Mao-Term,
// without `-e`, is passed over (terminalThemeLogic.js has the same check).
const LOOKUP_SCRIPT = `for t in "$@"; do
    p=$(command -v -- "$t" 2>/dev/null) || continue
    case "$t" in *mao-term) grep -qaF desktop.toml -- "$p" 2>/dev/null || continue ;; esac
    printf %s "$t"
    exit 0
done`;

// The argument array that runs `command` in a terminal.
function terminalCommand(terminal, command) {
    const name = terminal.slice(terminal.lastIndexOf("/") + 1);
    const between = Object.prototype.hasOwnProperty.call(TERMINAL_ARGS, name) ? TERMINAL_ARGS[name] : ["-e"];
    return [terminal].concat(between, command);
}

// { command, error }: the argument array to launch an application. error is
// "" or a translation key.
function launchCommand(command, inTerminal, terminal) {
    const args = Array.from(command ?? []).map(String);
    if (args.length === 0 || args[0] === "")
        return { command: [], error: "launcher.error.command" };
    if (!inTerminal)
        return { command: args, error: "" };
    if (terminal === "")
        return { command: [], error: "launcher.error.terminal" };
    return { command: terminalCommand(terminal, args), error: "" };
}
