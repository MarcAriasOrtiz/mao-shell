.pragma library

// Recently used files (COMPONENT_SPECS.md §25) from the freedesktop
// recently-used.xbel ($XDG_DATA_HOME/recently-used.xbel), which GTK and KDE
// applications keep. Pure helpers, so they can be tested. File names are
// data: they are never logged.

// Bytes of the file read at most; the newest entries are kept by date, not
// by position, so a cut file only loses some of them.
const MAX_BYTES = 4194304;
// Entries checked for existence, and shown.
const MAX_CANDIDATES = 60;
const MAX_SHOWN = 12;

// Prints the file ($1) up to $2 bytes; exit 2 when it does not exist.
const READ_SCRIPT = '[ -f "$1" ] || exit 2; head -c "$2" -- "$1"';

// Prints, NUL-terminated, the arguments that still exist as regular files.
const EXISTS_SCRIPT = 'for f; do [ -f "$f" ] && printf "%s\\0" "$f"; done; true';

const ENTITIES = { amp: "&", lt: "<", gt: ">", quot: "\"", apos: "'" };

function unescapeXml(text) {
    return String(text ?? "").replace(/&(amp|lt|gt|quot|apos|#\d+|#x[0-9a-fA-F]+);/g, (m, e) => {
        if (e[0] !== "#")
            return ENTITIES[e];
        const code = e[1] === "x" ? parseInt(e.slice(2), 16) : parseInt(e.slice(1), 10);
        return code > 0 && code < 0x110000 ? String.fromCodePoint(code) : "";
    });
}

// A local absolute path from a file:// URI, or "" (other schemes, hosts
// other than localhost, bad escapes, control characters).
function pathFromUri(uri) {
    const m = /^file:\/\/(localhost)?(\/[^?#]*)$/.exec(String(uri ?? ""));
    if (m === null)
        return "";
    let path;
    try {
        path = decodeURIComponent(m[2]);
    } catch (e) {
        return "";
    }
    // eslint-disable-next-line no-control-regex
    return /[\u0000-\u001f\u007f]/.test(path) ? "" : path;
}

// [{ path, time (ms) }] from the xbel text, newest first, one per path, at
// most `max`. time is the latest of modified and visited.
function parse(xbel, max) {
    const out = new Map();
    const re = /<bookmark\b([^>]*)>/g;
    let m;
    while ((m = re.exec(String(xbel ?? ""))) !== null) {
        const attrs = {};
        const are = /([a-zA-Z:_-]+)="([^"]*)"/g;
        let a;
        while ((a = are.exec(m[1])) !== null)
            attrs[a[1]] = unescapeXml(a[2]);
        const path = pathFromUri(attrs.href);
        if (path === "")
            continue;
        const time = Math.max(Date.parse(attrs.modified ?? "") || 0, Date.parse(attrs.visited ?? "") || 0, Date.parse(attrs.added ?? "") || 0);
        if (!out.has(path) || out.get(path) < time)
            out.set(path, time);
    }
    return Array.from(out, ([path, time]) => ({ path: path, time: time }))
        .sort((x, y) => y.time - x.time || (x.path < y.path ? -1 : 1))
        .slice(0, max ?? MAX_CANDIDATES);
}

// The entry shown: { path, name, dir (with "~"), time }.
function entry(item, home) {
    const path = item.path;
    const slash = path.lastIndexOf("/");
    const dir = slash <= 0 ? "/" : path.slice(0, slash);
    const h = String(home ?? "").replace(/\/+$/, "");
    const shown = h !== "" && (dir === h || dir.startsWith(`${h}/`)) ? `~${dir.slice(h.length)}` : dir;
    return { path: path, name: path.slice(slash + 1), dir: shown, folder: dir, time: item.time };
}

// EXISTS_SCRIPT's output as a Set of paths.
function parseExisting(output) {
    return new Set(String(output ?? "").split("\u0000").filter(p => p !== ""));
}
