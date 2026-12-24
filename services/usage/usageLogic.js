.pragma library

// Usage statistics (COMPONENT_SPECS.md §33, P5-020). Pure, so it can be unit
// tested. How many times each application was launched, each action run and
// each panel opened, for how many seconds each application was in use (its
// window focused, the user not idle) and the break time (the screen locked,
// counted as rest.lock): per day for the last DAYS days,
// for the current session, and running totals for "all".
//
// Data: {
//   version: 1,
//   days:    { "YYYY-MM-DD": bucket },
//   total:   bucket,
//   session: { key, start, bucket }   (key "" before a session is known)
// }
// bucket: { app: { id: n }, action: {...}, panel: {...}, time: { appId: seconds },
//           rest: { lock: seconds } }
// Day keys are local dates. Every function returns new data and never
// changes what it is given.

const VERSION = 1;
const COUNTS = ["app", "action", "panel"];
const KINDS = COUNTS.concat(["time", "rest"]);
const PERIODS = ["session", "today", "7", "30", "all"];
const DAYS = 30;
const MAX_IDS = 300;
const MAX_COUNT = 100000000;
// The longest stretch of time added at once: longer ones are a suspend or a
// stopped clock, not use.
const MAX_STRETCH = 600;
const DAY = /^\d{4}-\d{2}-\d{2}$/;

function emptyBucket() {
    return { app: {}, action: {}, panel: {}, time: {}, rest: {} };
}

function empty() {
    return { version: VERSION, days: {}, total: emptyBucket(), session: { key: "", start: 0, bucket: emptyBucket() } };
}

function validId(id) {
    // eslint-disable-next-line no-control-regex
    return typeof id === "string" && id.length >= 1 && id.length <= 200 && !/[\u0000-\u001f]/.test(id) && id !== "__proto__";
}

function validCount(n) {
    return Number.isInteger(n) && n >= 1 && n <= MAX_COUNT;
}

// "YYYY-MM-DD" of a Date, in local time.
function dayKey(date) {
    const pad = n => String(n).padStart(2, "0");
    return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;
}

// The day key `n` days before `day` (a day key).
function daysBefore(day, n) {
    const [y, m, d] = day.split("-").map(Number);
    return dayKey(new Date(y, m - 1, d - n, 12));
}

// Counts of one kind: valid ids and counts only, at most MAX_IDS (the
// highest kept).
function cleanCounts(raw) {
    const out = {};
    if (raw === null || typeof raw !== "object" || Array.isArray(raw))
        return out;
    const ids = Object.keys(raw).filter(id => validId(id) && validCount(raw[id]));
    ids.sort((a, b) => raw[b] - raw[a]).slice(0, MAX_IDS).forEach(id => out[id] = raw[id]);
    return out;
}

function cleanBucket(raw) {
    const out = {};
    for (const kind of KINDS)
        out[kind] = cleanCounts(raw?.[kind]);
    return out;
}

// Drops the days older than DAYS days before `today` (later days stay: the
// clock may have gone back).
function prune(data, today) {
    const first = daysBefore(today, DAYS - 1);
    const days = {};
    for (const day of Object.keys(data.days)) {
        if (day >= first)
            days[day] = data.days[day];
    }
    return Object.assign({}, data, { days: days });
}

// `amount` more for `id` of `kind`, in today's bucket, the totals and the
// session (once one is known).
function add(data, kind, id, amount, today) {
    const base = data ?? empty();
    const bump = (bucket) => {
        const counts = Object.assign({}, bucket[kind] ?? {});
        counts[id] = Math.min(MAX_COUNT, (counts[id] ?? 0) + amount);
        return Object.assign({}, bucket, { [kind]: cleanCounts(counts) });
    };
    const days = Object.assign({}, base.days);
    days[today] = bump(base.days[today] ?? emptyBucket());
    const session = base.session.key === "" ? base.session : Object.assign({}, base.session, { bucket: bump(base.session.bucket) });
    return prune({ version: VERSION, days: days, total: bump(base.total), session: session }, today);
}

// One use of `id` of `kind` ("app", "action" or "panel") on `today`.
// Unknown kinds or invalid ids leave the data as it is.
function record(data, kind, id, today) {
    if (!COUNTS.includes(kind) || !validId(id) || !DAY.test(String(today)))
        return data;
    return add(data, kind, id, 1, today);
}

// `seconds` of use of the application `appId` on `today` (whole seconds,
// at most MAX_STRETCH; anything else changes nothing).
function addTime(data, appId, seconds, today) {
    if (!validId(appId) || !Number.isInteger(seconds) || seconds < 1 || seconds > MAX_STRETCH || !DAY.test(String(today)))
        return data;
    return add(data, "time", appId, seconds, today);
}

// `seconds` of break on `today`: the screen was locked (the same limits as
// addTime).
function addRest(data, seconds, today) {
    if (!Number.isInteger(seconds) || seconds < 1 || seconds > MAX_STRETCH || !DAY.test(String(today)))
        return data;
    return add(data, "rest", "lock", seconds, today);
}

// Starts counting for the session `key` (logind's session timestamp) that
// began at `start` (ms). The same session keeps its counts; another one
// starts empty.
function startSession(data, key, start) {
    const base = data ?? empty();
    if (typeof key !== "string" || key === "" || key.length > 64 || base.session.key === key)
        return base;
    return Object.assign({}, base, { session: { key: key, start: Number.isFinite(start) && start > 0 ? start : 0, bucket: emptyBucket() } });
}

// [{ id, count }] of `kind` in `period` ("session", "today", "7", "30" or "all") up
// to `today`, most first (ties by id), at most `max`. For "time", count is
// seconds.
function top(data, kind, period, today, max) {
    if (!KINDS.includes(kind) || !PERIODS.includes(period) || data === null || data === undefined)
        return [];
    let counts = {};
    if (period === "all") {
        counts = data.total?.[kind] ?? {};
    } else if (period === "session") {
        counts = data.session?.bucket?.[kind] ?? {};
    } else {
        const first = period === "today" ? today : daysBefore(today, Number(period) - 1);
        for (const day of Object.keys(data.days ?? {})) {
            if (day < first || day > today)
                continue;
            const c = data.days[day][kind] ?? {};
            for (const id of Object.keys(c))
                counts[id] = (counts[id] ?? 0) + c[id];
        }
    }
    return Object.keys(counts).map(id => ({ id: id, count: counts[id] }))
        .sort((a, b) => b.count - a.count || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0))
        .slice(0, Math.max(0, max ?? MAX_IDS));
}

// The sum of `kind` in `period` (for "time", the seconds of use).
function sum(data, kind, period, today) {
    return top(data, kind, period, today, MAX_IDS).reduce((n, e) => n + e.count, 0);
}

// How a session splits (the wellbeing chart): the `maxApps` applications
// used most (`apps`: [{ id, count }] most first, seconds), the other
// applications together, the break and the rest of the session without
// activity (idle, or nothing focused). Returns [{ kind, id, seconds, share }]
// with kind "app", "others", "rest" or "idle", empty parts left out, shares
// adding up to 1. When the counted time is longer than `sessionSeconds` (a
// clock change), the shares are of the counted time.
function sessionShares(apps, restSeconds, sessionSeconds, maxApps) {
    const list = (apps ?? []).filter(a => validId(a?.id) && Number.isFinite(a?.count) && a.count > 0);
    const shown = list.slice(0, Math.max(0, maxApps));
    const others = list.slice(shown.length).reduce((n, a) => n + a.count, 0);
    const rest = Number.isFinite(restSeconds) && restSeconds > 0 ? restSeconds : 0;
    const counted = list.reduce((n, a) => n + a.count, 0) + rest;
    const session = Number.isFinite(sessionSeconds) && sessionSeconds > 0 ? sessionSeconds : 0;
    const total = Math.max(counted, session);
    if (total <= 0)
        return [];
    const parts = shown.map(a => ({ kind: "app", id: a.id, seconds: a.count }))
        .concat([{ kind: "others", id: "", seconds: others }, { kind: "rest", id: "", seconds: rest }, { kind: "idle", id: "", seconds: total - counted }]);
    return parts.filter(p => p.seconds > 0).map(p => Object.assign(p, { share: p.seconds / total }));
}

// The colour of a part of sessionShares, in one range taken from the
// palette (user request 2026-12-22): { role, strength }, a theme colour and
// how much of it over the surface (1 the colour itself). The applications
// are the primary colour, fading by their place (fixed order, never by
// size): the first full, the second 0.7, the other applications 0.45; the
// break is the muted text colour and no activity the faint one, so time in
// use stands out.
function partColor(part, index) {
    if (part?.kind === "app")
        return { role: "primary", strength: [1, 0.7][index] ?? 1 };
    if (part?.kind === "others")
        return { role: "primary", strength: 0.45 };
    if (part?.kind === "rest")
        return { role: "textMuted", strength: 1 };
    return { role: "textDisabled", strength: 0.6 };
}

// { hours, minutes } of a number of seconds (minutes rounded down).
function duration(seconds) {
    const total = Math.max(0, Math.floor(Number(seconds) / 60) || 0);
    return { hours: Math.floor(total / 60), minutes: total % 60 };
}

// A duration in at most two digits (user request 2026-12-22, the 1×1
// wellbeing tile): { amount, unit } with unit "m" under an hour (0 to 59),
// else "h" with one decimal under ten hours (1.5; rounded down, 2 not 2.0),
// whole hours from ten (at most 99).
function compactDuration(seconds) {
    const s = Math.max(0, Number(seconds) || 0);
    if (s < 3600)
        return { amount: Math.floor(s / 60), unit: "m" };
    if (s < 36000)
        return { amount: Math.floor(s / 360) / 10, unit: "h" };
    return { amount: Math.min(99, Math.floor(s / 3600)), unit: "h" };
}

// Reads the statistics file: { ok, data }. Invalid entries are dropped; a
// file that is not this format gives empty data and ok false.
function parse(text, today) {
    let raw;
    try {
        raw = JSON.parse(text);
    } catch (e) {
        return { ok: false, data: empty() };
    }
    if (raw === null || typeof raw !== "object" || raw.version !== VERSION)
        return { ok: false, data: empty() };
    const days = {};
    if (raw.days !== null && typeof raw.days === "object" && !Array.isArray(raw.days)) {
        for (const day of Object.keys(raw.days)) {
            if (DAY.test(day))
                days[day] = cleanBucket(raw.days[day]);
        }
    }
    const s = raw.session;
    const key = typeof s?.key === "string" && s.key.length <= 64 ? s.key : "";
    const session = { key: key, start: key !== "" && Number.isFinite(s.start) && s.start > 0 ? s.start : 0, bucket: key !== "" ? cleanBucket(s.bucket) : emptyBucket() };
    return { ok: true, data: prune({ version: VERSION, days: days, total: cleanBucket(raw.total), session: session }, today) };
}

function serialize(data) {
    return JSON.stringify(data ?? empty());
}
