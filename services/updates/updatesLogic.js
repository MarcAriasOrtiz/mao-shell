.pragma library

// Pure helpers for UpdateService (COMPONENT_SPECS.md §17). Command output and
// the cache are passed as text, so everything here can be unit tested
// without running checkupdates or yay.

const INTERVAL_MS = 3 * 60 * 60 * 1000;      // §17.4: every three hours
const RETRY_MS = 15 * 60 * 1000;             // first retry after a failed check
const STARTUP_DELAY_MS = 5000;               // a due check waits for the shell to settle
const CACHE_VERSION = 1;
const MAX_PACKAGES = 2000;

// Package names allowed by pacman/makepkg; versions are free-form but bounded.
const LINE = /^([a-z0-9@_+][a-z0-9@._+-]{0,127}) (\S{1,128}) -> (\S{1,128})(?: \[([0-9dhms ]{1,32})\])?$/i;

// "name old -> new" lines (checkupdates, yay -Qua). yay appends the AUR
// package's age as "[3d22h]". Other lines are ignored.
// Returns [{ name, from, to, ageHours }] (ageHours null when not given).
function parseUpdates(text) {
    const result = [];
    for (const raw of String(text ?? "").split("\n")) {
        const m = LINE.exec(raw.trim());
        if (!m)
            continue;
        result.push({ name: m[1], from: m[2], to: m[3], ageHours: parseAge(m[4]) });
        if (result.length >= MAX_PACKAGES)
            break;
    }
    return result;
}

// yay's age text ("3d22h", "45m", "1d") in whole hours, or null.
function parseAge(text) {
    const t = String(text ?? "").replace(/\s+/g, "");
    if (!/^(\d+d)?(\d+h)?(\d+m)?(\d+s)?$/.test(t) || t === "")
        return null;
    const part = unit => Number((new RegExp(`(\\d+)${unit}`).exec(t) ?? [0, 0])[1]);
    return part("d") * 24 + part("h") + Math.floor(part("m") / 60);
}

// Outcome of one source's run: { ok, packages } or { ok: false, reason }.
// checkupdates: 0 updates, 2 none, anything else failed.
// yay -Qua: 0 updates; 1 with no output at all means none; else failed.
function sourceResult(source, run) {
    if (run.outcome === "timeout")
        return { ok: false, reason: "timed out" };
    if (run.outcome === "ok")
        return { ok: true, packages: parseUpdates(run.stdout) };
    const quiet = String(run.stdout ?? "").trim() === "" && String(run.stderr ?? "").trim() === "";
    if (source === "official" && run.exitCode === 2)
        return { ok: true, packages: [] };
    if (source === "aur" && run.exitCode === 1 && quiet)
        return { ok: true, packages: [] };
    return { ok: false, reason: `exit ${run.exitCode}` };
}

// What the terminal runs: yay, which also updates the official packages, or
// pacman without it. Both ask before installing. `message` is shown at the end,
// so the result can be read before the window closes.
function terminalCommand(message) {
    const script = "if command -v yay >/dev/null 2>&1; then yay -Syu; else sudo pacman -Syu; fi; printf '\\n%s' \"$1\"; read -r _";
    return ["sh", "-c", script, "sh", String(message)];
}

// Distinct package names across both sources (§17.2: no double counting).
function total(official, aur) {
    const names = new Set();
    for (const p of (official ?? []).concat(aur ?? []))
        names.add(p.name);
    return names.size;
}

// When the next check is due (ms since the epoch).
// lastCheck: the last attempt; failures: consecutive failed checks.
function nextDue(lastCheck, failures) {
    if (!lastCheck)
        return 0;
    if (failures > 0)
        return lastCheck + Math.min(INTERVAL_MS, RETRY_MS * Math.pow(2, Math.min(failures - 1, 10)));
    return lastCheck + INTERVAL_MS;
}

// The cache file's content, or null if it is not a valid cache.
function parseCache(text) {
    let data;
    try {
        data = JSON.parse(String(text ?? ""));
    } catch (e) {
        return null;
    }
    if (!data || data.version !== CACHE_VERSION || typeof data.lastCheck !== "number")
        return null;
    const statuses = ["unknown", "ok", "failed", "unavailable"];
    const source = s => s && Array.isArray(s.packages) && (s.checkedAt === null || typeof s.checkedAt === "number")
        ? { status: statuses.includes(s.status) ? s.status : "unknown", packages: s.packages.filter(p => p && LINE.test(`${p.name} ${p.from} -> ${p.to}`)).slice(0, MAX_PACKAGES).map(p => ({ name: p.name, from: p.from, to: p.to, ageHours: Number.isFinite(p.ageHours) ? p.ageHours : null })), checkedAt: s.checkedAt }
        : { status: "unknown", packages: [], checkedAt: null };
    return {
        lastCheck: data.lastCheck,
        failures: Number.isInteger(data.failures) && data.failures >= 0 ? data.failures : 0,
        official: source(data.official),
        aur: source(data.aur)
    };
}

function serializeCache(state) {
    return JSON.stringify({
        version: CACHE_VERSION,
        lastCheck: state.lastCheck,
        failures: state.failures,
        official: state.official,
        aur: state.aur
    }, null, 2) + "\n";
}
