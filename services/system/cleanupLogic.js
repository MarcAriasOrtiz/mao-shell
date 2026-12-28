.pragma library

// Pure logic for CleanupService (COMPONENT_SPECS.md §42, P7-001): what
// scripts/cleanup.sh prints, and what a terminal runs to free the system's.

const IDS = ["spotify", "brave", "firefox", "chrome", "chromium", "thumbnails", "wallust", "devtools", "logs", "crashes", "builds", "packages", "orphans", "trash"];
const HISTORY_MAX = 200;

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

// `clean --plain` -> { freed, busy: [ids], failed: [ids] }.
function parseClean(output) {
    const out = { freed: 0, busy: [], failed: [] };
    for (const line of String(output ?? "").split("\n")) {
        const [result, id, size] = line.split("\t");
        if (!IDS.includes(id) || bytes(size) < 0)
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
