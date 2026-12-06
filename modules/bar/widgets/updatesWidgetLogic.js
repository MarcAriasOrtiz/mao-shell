.pragma library

// States and texts of the update widget. Pure. Inputs are UpdateService's values.

// "unavailable" (no tool), "failed", "pending", "unknown" (never checked) or "none".
function state(status, checkFailed, count, lastCheck) {
    if (status === "unavailable")
        return "unavailable";
    if (checkFailed)
        return "failed";
    if (count > 0)
        return "pending";
    return lastCheck > 0 ? "none" : "unknown";
}

// Every state has its own icon or no count: colour is never the only difference.
const ICONS = { failed: "updates-failed", pending: "updates-available" };
const TONES = { failed: "error", pending: "warning", none: "success" };

function icon(state) {
    return ICONS[state] ?? "updates";
}

function tone(state) {
    return TONES[state] ?? "muted";
}

// Hours since the newest pending AUR package was modified, or null without a
// reliable age. Ages count from the check that read them.
function newestAge(aur, now) {
    if (aur?.status !== "ok" || typeof aur.checkedAt !== "number")
        return null;
    const ages = aur.packages.map(p => p.ageHours).filter(h => typeof h === "number");
    if (ages.length === 0)
        return null;
    return Math.max(0, Math.min.apply(null, ages) + Math.floor((now - aur.checkedAt) / 3600000));
}

// { key, n }: a translation of a time in minutes.
function ago(minutes) {
    const m = Math.max(0, Math.floor(minutes));
    if (m < 1)
        return { key: "time.now", n: 0 };
    if (m < 60)
        return { key: "time.minutes", n: m };
    if (m < 48 * 60)
        return { key: "time.hours", n: Math.floor(m / 60) };
    return { key: "time.days", n: Math.floor(m / 1440) };
}

// Pending packages of both sources, once each, by name: [{ name, from, to, aur }].
function merged(official, aur) {
    const seen = {};
    const add = (p, isAur) => {
        if (!Object.prototype.hasOwnProperty.call(seen, p.name))
            seen[p.name] = { name: p.name, from: p.from, to: p.to, aur: isAur };
    };
    (official?.packages ?? []).forEach(p => add(p, false));
    (aur?.packages ?? []).forEach(p => add(p, true));
    return Object.values(seen).sort((a, b) => a.name.localeCompare(b.name));
}

// Translation key of one source's result.
function sourceKey(source) {
    return `updates.source.${["ok", "failed", "unavailable"].includes(source?.status) ? source.status : "unknown"}`;
}
