.pragma library

// Pure logic for CleanupService (COMPONENT_SPECS.md §42, P7-001): what
// scripts/cleanup.sh prints, and what a terminal runs to free the system's.

const IDS = ["spotify", "brave", "firefox", "chrome", "chromium", "thumbnails", "wallust", "devtools", "logs", "crashes", "builds", "packages", "orphans", "trash"];
const HISTORY_MAX = 200;
// The largest ones usually take the vivid colours; the second is often almost white
// (themeLogic.categoryColours).
const COLOUR_ORDER = ["spotify", "chromium", "wallust", "packages", "brave", "builds", "firefox", "crashes", "devtools", "orphans", "trash", "thumbnails", "logs", "chrome"];

function bytes(text) {
    return /^\d{1,15}$/.test(text ?? "") ? Number(text) : -1;
}

// `scan --plain` -> [{ id, level, owner, state, bytes }], largest first.
function parseScan(output) {
    const out = [];
    for (const line of String(output ?? "").split("\n")) {
        const [id, level, owner, state, size] = line.split("\t");
        if (IDS.includes(id) && ["safe", "deep"].includes(level) && ["user", "root"].includes(owner) && ["ready", "busy"].includes(state) && bytes(size) > 0)
            out.push({ id: id, level: level, owner: owner, state: state, bytes: bytes(size) });
    }
    return out.sort((a, b) => b.bytes - a.bytes);
}

// Its "disk" line -> { used, size }, or null.
function parseDisk(output) {
    const found = /^disk\t(\d{1,15})\t(\d{1,15})$/m.exec(String(output ?? ""));
    return found && Number(found[2]) > 0 ? { used: Number(found[1]), size: Number(found[2]) } : null;
}

// `show --plain` -> [{ name, bytes }].
function parseContents(output) {
    return String(output ?? "").split("\n").map(l => /^(\d{1,15})\t(.+)$/.exec(l)).filter(m => m !== null)
        .map(m => ({ name: m[2], bytes: Number(m[1]) }));
}

// A "progress" line of `clean --plain` -> { id, bytes }, or null.
function parseProgress(line) {
    const [word, id, size] = String(line ?? "").split("\t");
    return word === "progress" && IDS.includes(id) && bytes(size) > 0 ? { id: id, bytes: bytes(size) } : null;
}

// Safe ones first, then deep, each the largest first (as they come).
function ordered(items) {
    return (items ?? []).filter(i => i.level === "safe").concat((items ?? []).filter(i => i.level === "deep"));
}

// How much a square stands for, so that at most `max` are drawn: 1, 2 or 5
// times a power of ten of KB, MB or GB.
function squareSize(items, max) {
    for (const unit of [1024, 1048576, 1073741824]) {
        for (const n of [1, 2, 5, 10, 20, 50, 100, 200, 500]) {
            if ((items ?? []).reduce((all, i) => all + Math.max(1, Math.round(i.bytes / (unit * n))), 0) <= max)
                return unit * n;
        }
    }
    return 1099511627776;
}

// The squares of the map: [{ id, keep }], in the items' order. A square goes
// away once the share of its item that is left is not above `keep`; they are
// spread, so that an item thins out all over instead of from one end.
function squares(items, unit) {
    const out = [];
    for (const item of items ?? []) {
        const n = Math.max(1, Math.round(item.bytes / unit));
        for (let i = 0; i < n; i++)
            out.push({ id: item.id, keep: (i * 0.6180339887) % 1 });
    }
    return out;
}

// The map's squares and their size, always together: new items with the size of
// the old ones could be millions of squares.
function map(items, max) {
    const unit = squareSize(items, max);
    return { unit: unit, squares: squares(items, unit) };
}

// `large --plain` -> [{ path, name, folder, bytes, modified (ms) }], as they
// come (largest first). `folder` is shown: relative to the home.
function parseLarge(output, home) {
    const out = [];
    for (const entry of String(output ?? "").split("\u0000")) {
        const m = /^(\d{1,15})\t(\d+)[\d.]*\t(\/[^]+)$/.exec(entry);
        if (m === null)
            continue;
        const cut = m[3].lastIndexOf("/");
        const folder = m[3].slice(0, cut);
        const base = String(home ?? "").replace(/\/+$/, "");
        out.push({ path: m[3], name: m[3].slice(cut + 1), bytes: Number(m[1]), modified: Number(m[2]) * 1000,
            folder: base !== "" && (folder === base || folder.startsWith(`${base}/`)) ? `~${folder.slice(base.length)}` : folder });
    }
    return out;
}

// `discard --plain` -> { moved, bytes, busy, failed } (counts).
function parseDiscard(output) {
    const out = { moved: 0, bytes: 0, busy: 0, failed: 0 };
    for (const line of String(output ?? "").split("\n")) {
        const [result, size] = line.split("\t");
        if (!["moved", "busy", "failed"].includes(result) || bytes(size) < 0)
            continue;
        out[result]++;
        if (result === "moved")
            out.bytes += bytes(size);
    }
    return out;
}

// `clean --plain` -> { freed, busy: [ids], failed: [ids] }.
function parseClean(output) {
    const out = { freed: 0, busy: [], failed: [] };
    for (const line of String(output ?? "").split("\n")) {
        const [result, id, size] = line.split("\t");
        if (!["freed", "busy", "failed"].includes(result) || !IDS.includes(id) || bytes(size) < 0)
            continue;
        out.freed += bytes(size);
        if (result === "busy" || result === "failed")
            out[result].push(id);
    }
    return out;
}

// The history file -> cleanups [{ time (ms), freed, ids }], newest first. What
// was freed within a minute of the one before is the same cleanup.
function parseHistory(text) {
    const out = [];
    let last = 0;
    for (const line of String(text ?? "").split("\n")) {
        const [time, id, size] = line.split("\t");
        if (bytes(time) <= 0 || !IDS.includes(id) || bytes(size) <= 0)
            continue;
        const now = bytes(time) * 1000;
        const same = out.length > 0 && now >= last && now - last <= 60000;
        last = now;
        if (!same)
            out.push({ time: now, freed: 0, ids: [] });
        const entry = out[out.length - 1];
        entry.freed += bytes(size);
        if (!entry.ids.includes(id))
            entry.ids.push(id);
    }
    return out.reverse().slice(0, HISTORY_MAX);
}

// Of the names asked for, those that can be freed now, by who owns them.
function choose(items, ids) {
    const found = (items ?? []).filter(i => (ids ?? []).includes(i.id) && i.state === "ready");
    return {
        user: found.filter(i => i.owner === "user"),
        root: found.filter(i => i.owner === "root")
    };
}

function sum(items) {
    return (items ?? []).reduce((all, i) => all + i.bytes, 0);
}

// 1536 -> "1.5 KB", in steps of 1024 like the file manager.
function size(value, locale) {
    const units = ["B", "KB", "MB", "GB", "TB"];
    let n = Math.max(0, Number(value) || 0);
    let unit = 0;
    while (unit < units.length - 1 && Math.round(n) >= 1024) {
        n /= 1024;
        unit++;
    }
    const digits = unit > 0 && n < 10 ? 1 : 0;
    return `${locale ? Number(n).toLocaleString(locale, "f", digits) : n.toFixed(digits)} ${units[unit]}`;
}

// The script asks by itself; the window waits, so the result can be read.
function terminalCommand(script, ids, message) {
    return ["sh", "-c", "s=$1; m=$2; shift 2; bash \"$s\" clean \"$@\"; printf '\\n%s' \"$m\"; read -r _", "sh", script, message].concat(ids);
}
