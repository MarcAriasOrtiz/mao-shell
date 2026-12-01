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

const HISTORY_SIZE = 100;

function urgencyName(value) {
    return URGENCIES[value] ?? "normal";
}

function closeReasonName(value) {
    return CLOSE_REASONS[value] ?? "closed";
}

// How long a notification stays before it expires, in ms, or 0 for never.
// expireTimeout is the application's request: -1 (or any negative) means the
// server default, 0 means never (persistent), anything else is honoured.
function expiryMs(expireTimeout, urgency) {
    const t = Number(expireTimeout);
    if (!Number.isFinite(t) || t < 0)
        return DEFAULT_MS[urgency] ?? DEFAULT_MS.normal;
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
