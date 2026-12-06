.pragma library

// Pure helpers for NotificationService (COMPONENT_SPECS.md §22). Notifications
// are passed as plain objects, so everything here can be unit tested without
// D-Bus.

const NAME = "org.freedesktop.Notifications";

// NotificationUrgency values (Quickshell.Services.Notifications): Low, Normal, Critical.
const URGENCIES = ["low", "normal", "critical"];

// Default display times (§22.4): normal five seconds, important (critical)
// ten seconds.
const DEFAULT_MS = { low: 5000, normal: 5000, critical: 10000 };

// NotificationCloseReason values: Expired = 1, Dismissed = 2, CloseRequested = 3.
const CLOSE_REASONS = { 1: "expired", 2: "dismissed", 3: "closed" };

const HISTORY_SIZE = 500;
const HISTORY_MS = 7 * 24 * 60 * 60 * 1000;  // §22.6: seven days
const HISTORY_VERSION = 1;
const MAX_APP = 100;
const MAX_SUMMARY = 200;
const MAX_BODY = 2000;
const MAX_ACTIONS = 6;

const KINDS = ["info", "warning", "error"];
const ERROR_MS = 10000;
const MAX_RULES = 100;

// What a notification is, from its metadata only, never from its text: its
// category, else the name of its icon. It decides the looks, not the importance.
function kind(category, icons) {
    if (/\.error$/.test(String(category ?? "")) || category === "email.bounced")
        return "error";
    let found = "info";
    for (const icon of icons ?? []) {
        const name = String(icon ?? "").split(/[?#]/)[0].split("/").pop().replace(/\.(png|svg|xpm)$/, "").replace(/-symbolic$/, "");
        if (/(^|-)error$/.test(name))
            return "error";
        if (/(^|-)warning$/.test(name))
            found = "warning";
    }
    return found;
}

// The user's rule for an application ({ app, urgency, kind }), or null.
function rule(rules, appName) {
    const app = String(appName ?? "").toLowerCase();
    return (Array.isArray(rules) ? rules : []).find(r => r !== null && typeof r === "object" && typeof r.app === "string" && r.app.toLowerCase() === app) ?? null;
}

// { urgency, kind } with the user's rule over what the application says.
function classify(urgency, kindName, found) {
    return {
        urgency: URGENCIES.includes(found?.urgency) ? found.urgency : urgency,
        kind: KINDS.includes(found?.kind) ? found.kind : kindName
    };
}

// The rules with this one set; without urgency and kind ("") it is removed.
// null when a value is not valid.
function withRule(rules, appName, urgency, kindName) {
    const app = text(appName, MAX_APP, false);
    if (app === "" || (urgency !== "" && !URGENCIES.includes(urgency)) || (kindName !== "" && !KINDS.includes(kindName)))
        return null;
    const others = (Array.isArray(rules) ? rules : []).filter(r => rule([r], app) === null);
    if (urgency === "" && kindName === "")
        return others;
    const added = { app: app };
    if (urgency !== "")
        added.urgency = urgency;
    if (kindName !== "")
        added.kind = kindName;
    return others.concat([added]).slice(-MAX_RULES);
}

// Text from an application: untrusted, so bounded and without control
// characters (line breaks stay when asked). It is always shown as plain text.
function text(value, max, lines) {
    const t = String(value ?? "").replace(lines ? /[\u0000-\u0009\u000b-\u001f\u007f\u202a-\u202e\u2066-\u2069]/g : /[\u0000-\u001f\u007f\u202a-\u202e\u2066-\u2069]/g, " ").trim();
    return t.length > max ? `${t.slice(0, max - 1)}…` : t;
}

// An image only from Quickshell's own providers or a local file, else "".
function safeImage(url) {
    const u = String(url ?? "");
    if (u.startsWith("/"))
        return `file://${encodeURI(u).replace(/[?#]/g, encodeURIComponent)}`;
    return /^image:\/\/[a-z]+\//.test(u) || /^file:\/\/\//.test(u) ? u : "";
}

function actions(list) {
    return Array.from(list ?? []).slice(0, MAX_ACTIONS).map(a => ({ id: String(a.identifier), text: text(a.text, 60, false) }));
}

// Entries of one application together, newest first:
// [{ app, items }]. The order of the list is kept inside each one.
function groups(list) {
    const found = {};
    const out = [];
    for (const item of list ?? []) {
        const app = `app:${item.appName}`;
        if (!found[app]) {
            found[app] = { app: item.appName, items: [] };
            out.push(found[app]);
        }
        found[app].items.push(item);
    }
    return out;
}

// Rows of the history list: a header per application and, when it is expanded,
// its entries; collapsed, only the newest one.
function rows(history, expanded) {
    const out = [];
    for (const group of groups(history)) {
        const open = (expanded ?? []).includes(group.app);
        out.push({ header: true, app: group.app, count: group.items.length, open: open, entry: null });
        for (const entry of open ? group.items : group.items.slice(0, 1))
            out.push({ header: false, app: group.app, count: 0, open: open, entry: entry });
    }
    return out;
}

// Without the entries older than seven days (active ones stay).
function prune(history, now) {
    return (history ?? []).filter(e => e.closed === null || now - e.time < HISTORY_MS);
}

function serialize(history) {
    return JSON.stringify({ version: HISTORY_VERSION, entries: history.map(e => ({
        appName: e.appName, summary: e.summary, body: e.body, urgency: e.urgency, kind: e.kind, time: e.time, read: e.read, closed: e.closed
    })) });
}

// The entries of the file, or null when it is not valid. They belong to an
// earlier session: id 0 and never active.
function deserialize(content, now) {
    if (String(content ?? "").trim() === "")
        return [];
    let data;
    try {
        data = JSON.parse(content);
    } catch (e) {
        return null;
    }
    if (data === null || typeof data !== "object" || data.version !== HISTORY_VERSION || !Array.isArray(data.entries))
        return null;
    const entries = data.entries.filter(e => e !== null && typeof e === "object" && typeof e.time === "number" && isFinite(e.time) && e.time <= now).map(e => ({
        id: 0,
        appName: text(e.appName, MAX_APP, false),
        summary: text(e.summary, MAX_SUMMARY, false),
        body: text(e.body, MAX_BODY, true),
        urgency: URGENCIES.includes(e.urgency) ? e.urgency : "normal",
        kind: KINDS.includes(e.kind) ? e.kind : "info",
        time: e.time,
        read: e.read === true,
        closed: Object.values(CLOSE_REASONS).includes(e.closed) ? e.closed : "closed"
    }));
    return prune(entries, now).slice(0, HISTORY_SIZE);
}

function urgencyName(value) {
    return URGENCIES[value] ?? "normal";
}

function closeReasonName(value) {
    return CLOSE_REASONS[value] ?? "closed";
}

// How long a notification stays before it expires, in ms, or 0 for never.
// expireTimeout is the application's request: -1 (or any negative) means the
// server default, 0 means never (persistent), anything else is honoured.
function expiryMs(expireTimeout, urgency, kindName) {
    const t = Number(expireTimeout);
    if (!Number.isFinite(t) || t < 0)
        return Math.max(DEFAULT_MS[urgency] ?? DEFAULT_MS.normal, kindName === "error" ? ERROR_MS : 0);
    return Math.round(t);
}

// Whether the server may run: only on a private session bus (run-nested.sh
// --private-bus and the integration tests) until the production switch.
function isolated(privateFlag, ownBus, userBus) {
    return privateFlag === "1" && !!ownBus && !!userBus && ownBus !== userBus;
}

// The answer of `busctl call ... NameHasOwner s NAME` ("b true" or
// "b false"), or null for anything else.
function parseHasOwner(text) {
    const t = String(text ?? "").trim();
    return t === "b true" ? true : t === "b false" ? false : null;
}

// The process name owning a bus name, from `busctl --user status NAME`
// ("Comm=dunst"), or "".
function ownerName(text) {
    const m = /^Comm=([^\n]{1,64})$/m.exec(String(text ?? ""));
    return m ? m[1].trim() : "";
}

// Adds or updates the history entry for a notification (newest first) and
// keeps at most `size` entries. Returns a new array.
function record(history, entry, size) {
    const list = (Array.isArray(history) ? history : []).filter(e => e.id !== entry.id);
    const old = (Array.isArray(history) ? history : []).find(e => e.id === entry.id);
    const merged = old ? Object.assign({}, old, entry, { time: old.time, read: false }) : Object.assign({ read: false, closed: null }, entry);
    return [merged].concat(list).slice(0, size > 0 ? size : HISTORY_SIZE);
}

// Marks a history entry as closed with a reason. Returns a new array.
function close(history, id, reason) {
    return (Array.isArray(history) ? history : []).map(e => e.id === id ? Object.assign({}, e, { closed: reason }) : e);
}
