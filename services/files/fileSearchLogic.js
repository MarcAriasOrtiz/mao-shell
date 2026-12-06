.pragma library

// File search of the launcher (COMPONENT_SPECS.md §19.3). Pure, so it can be
// unit tested: the find patterns for a query, reading find's output and
// ordering the results. File names are data: they reach find only as glob
// patterns in its argument list, and they are never logged.

const MIN_QUERY = 2;
const MAX_QUERY = 128;
// Matches find may print before it is stopped, and results shown.
const MAX_FOUND = 2000;
const MAX_RESULTS = 50;
// A search runs twice: first down to QUICK_DEPTH folders (tens of
// milliseconds in a large home), then the whole tree (about a second).
const QUICK_DEPTH = 4;
const FULL_DEPTH = 1000;

// The find script run by FileService, with every value as an argument:
// $1 the directory, $2 "-iname" or "-ipath", $3 the substring pattern,
// $4 the fuzzy pattern, $5 MAX_FOUND, $6 the maximum depth. Each match is printed as
// "<s|f><type><path relative to $1>\0" (s: substring, f: fuzzy only).
const SCRIPT = 'find "$1" -xdev -mindepth 1 -maxdepth "$6" \\( "$2" "$3" -printf "s%y%P\\0" \\) -o \\( "$2" "$4" -printf "f%y%P\\0" \\) 2>/dev/null | head -z -n "$5"';

// The file search part of a launcher query ("f notes" -> "notes"), or null
// when the query is not in file mode. The space is required, as for "c".
function query(text) {
    const m = /^f\s+/.exec(String(text ?? ""));
    return m ? String(text).slice(m[0].length).trim() : null;
}

// Escapes glob characters so that a query matches them literally.
function escapeGlob(text) {
    return String(text).replace(/[\\*?[\]]/g, c => `\\${c}`);
}

// The find arguments for a query: { test, substring, fuzzy } or null when it
// is too short or too long. A query with "/" is matched against the path
// below the home directory, otherwise against the name. The fuzzy pattern
// takes the query's characters in order, with anything between them.
function patterns(text) {
    const q = String(text ?? "").trim();
    if (q.length < MIN_QUERY || q.length > MAX_QUERY)
        return null;
    // eslint-disable-next-line no-control-regex
    if (/[\u0000-\u001f\u007f]/.test(q))
        return null;
    const chars = Array.from(q.replace(/\s+/g, ""));
    return {
        test: q.includes("/") ? "-ipath" : "-iname",
        substring: `*${escapeGlob(q)}*`,
        fuzzy: `*${chars.map(escapeGlob).join("*")}*`
    };
}

// find's output as [{ path, name, dir, kind, substring }]: path relative to
// the searched directory, kind "d" (directory), "f" (file), "l" (link) or
// "o" (other). Malformed entries are skipped.
function parse(output) {
    const out = [];
    for (const record of String(output ?? "").split("\u0000")) {
        if (record.length < 3 || (record[0] !== "s" && record[0] !== "f"))
            continue;
        const path = record.slice(2);
        const slash = path.lastIndexOf("/");
        out.push({
            path: path,
            name: path.slice(slash + 1),
            dir: slash < 0 ? "" : path.slice(0, slash),
            kind: "dfl".includes(record[1]) ? record[1] : "o",
            substring: record[0] === "s"
        });
    }
    return out;
}

// Orders results for a query: whole name, name start, name contains, path
// contains, then fuzzy; within each, fewer folders and shorter paths first.
// At most `max` results.
function rank(entries, text, max) {
    const q = String(text ?? "").trim().toLowerCase();
    const scored = (entries ?? []).map(e => {
        const name = e.name.toLowerCase();
        const score = name === q ? 0 : name.startsWith(q) ? 1 : name.includes(q) ? 2 : e.path.toLowerCase().includes(q) ? 3 : 4;
        return { entry: e, score: score, depth: e.path.split("/").length, length: e.path.length };
    });
    scored.sort((a, b) => a.score - b.score || a.depth - b.depth || a.length - b.length || (a.entry.path < b.entry.path ? -1 : 1));
    return scored.slice(0, max ?? MAX_RESULTS).map(s => s.entry);
}

// A folder for display: "~" for the home directory itself, "~/<dir>" below it.
function displayDir(dir) {
    return dir === "" ? "~" : `~/${dir}`;
}
