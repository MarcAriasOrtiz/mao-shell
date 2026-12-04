.pragma library

// Pure logic for TrayService: item summaries, keys, visibility and menu
// entries. No I/O; everything comes in as arguments.

const WATCHER = "org.kde.StatusNotifierWatcher";
const MAX_TEXT = 200;
const MAX_HIDDEN = 100;

const STATUSES = ["passive", "active", "needsAttention"];
const CATEGORIES = ["applicationStatus", "communications", "systemServices", "hardware"];
const BUTTONS = ["none", "checkbox", "radio"];

// Text an application sent: control characters removed, whitespace collapsed,
// bounded. Markup (tooltips may carry HTML) is removed, since it is shown as
// plain text.
function clean(text, max) {
    let t = String(text ?? "").replace(/<[^>]*>/g, " ");
    t = t.replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&#39;/g, "'").replace(/&amp;/g, "&");
    // eslint-disable-next-line no-control-regex
    t = t.replace(/[\u0000-\u001f\u007f]+/g, " ").replace(/\s+/g, " ").trim();
    const limit = max ?? MAX_TEXT;
    return t.length > limit ? `${t.slice(0, limit - 1)}…` : t;
}

// dbusmenu labels mark the access key with "_" ("__" is a literal one).
function menuText(text) {
    return clean(String(text ?? "").replace(/__|_/g, m => m === "__" ? "_" : ""));
}

// Quickshell's Status and Category enums are numbers in this order.
function statusName(value) {
    return STATUSES[value] ?? "active";
}

function categoryName(value) {
    return CATEGORIES[value] ?? "applicationStatus";
}

function buttonName(value) {
    return BUTTONS[value] ?? "none";
}

// A stable key per item: its application id, with "#2", "#3"... for later
// items with the same id. ids is the list of ids in the watcher's order.
function keys(ids) {
    const seen = {};
    return ids.map(raw => {
        const id = clean(raw, 100) || "item";
        seen[id] = (seen[id] ?? 0) + 1;
        return seen[id] === 1 ? id : `${id}#${seen[id]}`;
    });
}

// Only image URLs Quickshell produces, or local files, are shown.
function iconSource(icon) {
    const s = String(icon ?? "");
    return /^(image:\/\/|file:\/\/|\/)/.test(s) ? s : "";
}

// Whether an item is on the bar or only in the overflow: hidden by the user,
// or passive while passive items are not shown.
function shown(item, hidden, showPassive) {
    if ((hidden ?? []).includes(item.id))
        return false;
    return item.status !== "passive" || !!showPassive;
}

// The tray.hidden list with id added or removed, or null for an invalid id.
function withHidden(hidden, id, hide) {
    const name = clean(id, 100);
    if (name === "" || name !== id)
        return null;
    const rest = (hidden ?? []).filter(h => typeof h === "string" && h !== name);
    return hide ? rest.concat([name]).slice(-MAX_HIDDEN) : rest;
}

// A plain summary of one menu entry (Quickshell's QsMenuEntry), for the views
// and IPC.
function entrySummary(e) {
    return {
        text: e.isSeparator ? "" : menuText(e.text),
        icon: iconSource(e.icon),
        enabled: !!e.enabled,
        separator: !!e.isSeparator,
        button: buttonName(e.buttonType),
        checked: e.checkState === 2,
        partial: e.checkState === 1,
        hasChildren: !!e.hasChildren
    };
}

// "b true" / "b false" from busctl ... NameHasOwner, else null.
function parseHasOwner(text) {
    const t = String(text ?? "").trim();
    return t === "b true" ? true : t === "b false" ? false : null;
}

function isolated(privateFlag, ownBus, userBus) {
    return privateFlag === "1" && !!ownBus && !!userBus && ownBus !== userBus;
}
