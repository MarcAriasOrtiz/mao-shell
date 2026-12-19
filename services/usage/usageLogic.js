.pragma library

// Usage statistics (COMPONENT_SPECS.md §33, P5-020). Pure, so it can be unit
// tested. How many times each application was launched, each action run and
// each panel opened: per day for the last DAYS days, and running totals for
// "all". Counts only, no times of use.
//
// Data: {
//   version: 1,
//   days:  { "YYYY-MM-DD": { app: { id: n }, action: {...}, panel: {...} } },
//   total: { app: { id: n }, action: {...}, panel: {...} }
// }
// Day keys are local dates. Every function returns new data and never
// changes what it is given.

const VERSION = 1;
const KINDS = ["app", "action", "panel"];
const PERIODS = ["7", "30", "all"];
const DAYS = 30;
const MAX_IDS = 300;
const MAX_COUNT = 100000000;
const DAY = /^\d{4}-\d{2}-\d{2}$/;

function empty() {
    return { version: VERSION, days: {}, total: { app: {}, action: {}, panel: {} } };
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
// highest counts kept).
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
    return { version: VERSION, days: days, total: data.total };
}

// One use of `id` of `kind` on `today`. Unknown kinds or invalid ids leave
// the data as it is.
function record(data, kind, id, today) {
    if (!KINDS.includes(kind) || !validId(id) || !DAY.test(String(today)))
        return data;
    const base = data ?? empty();
    const bump = (counts) => {
        const next = Object.assign({}, counts);
        next[id] = Math.min(MAX_COUNT, (next[id] ?? 0) + 1);
        return cleanCounts(next);
    };
    const bucket = base.days[today] ?? { app: {}, action: {}, panel: {} };
    const days = Object.assign({}, base.days);
    days[today] = Object.assign({}, bucket, { [kind]: bump(bucket[kind] ?? {}) });
    const total = Object.assign({}, base.total, { [kind]: bump(base.total[kind] ?? {}) });
    return prune({ version: VERSION, days: days, total: total }, today);
}

// [{ id, count }] of `kind` in `period` ("7", "30" or "all") up to `today`,
// most used first (ties by id), at most `max`.
function top(data, kind, period, today, max) {
    if (!KINDS.includes(kind) || !PERIODS.includes(period) || data === null || data === undefined)
        return [];
    let counts = {};
    if (period === "all") {
        counts = data.total?.[kind] ?? {};
    } else {
        const first = daysBefore(today, Number(period) - 1);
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
    return { ok: true, data: prune({ version: VERSION, days: days, total: cleanBucket(raw.total) }, today) };
}

function serialize(data) {
    return JSON.stringify(data ?? empty());
}
