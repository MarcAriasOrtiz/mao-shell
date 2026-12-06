.pragma library

// Panel state logic for PanelService. Pure, so it can be unit tested.
//
// The state is { name, screen, mode, view, subpanels }: the open panel's name
// (the widget id or surface that owns it), the monitor it is open on, its main
// view, its open subpanels (oldest first) and its mode:
//   "hover"  - contextual: opened by hovering its trigger, information only,
//              closed when the pointer leaves trigger and panel;
//   "pinned" - opened by a click or IPC; takes keyboard focus and closes with
//              Escape, a click outside or the trigger again.
// One panel is open at a time. A hover panel never replaces a pinned one.

const CLOSED = Object.freeze({ name: "", screen: "", mode: "", view: "", subpanels: Object.freeze([]) });
const MAX_SUBPANELS = 2;
const MODES = ["hover", "pinned"];
const NAME_PATTERN = /^[A-Za-z0-9_.@-]{1,64}$/;

function isValidName(value) {
    return typeof value === "string" && NAME_PATTERN.test(value);
}

function same(a, b) {
    return a.name === b.name && a.screen === b.screen && a.mode === b.mode
        && a.view === b.view && a.subpanels.join(" ") === b.subpanels.join(" ");
}

// True when both states are the same panel on the same monitor.
function samePanel(a, b) {
    return a.name === b.name && a.screen === b.screen;
}

// Returns the new state. Invalid input leaves the state unchanged.
function open(state, name, screen, mode) {
    if (!isValidName(name) || !isValidName(screen) || !MODES.includes(mode))
        return state;
    if (mode === "hover" && state.mode === "pinned")
        return state;
    if (state.name === name && state.screen === screen && state.mode === mode)
        return state;
    return { name: name, screen: screen, mode: mode, view: "", subpanels: [] };
}

// Closes the open panel; when `name` is given, only if it is that panel.
function close(state, name) {
    if (name !== undefined && name !== "" && name !== state.name)
        return state;
    return CLOSED;
}

// Closes a hover panel; a pinned panel or another panel stays open.
function closeHover(state, name) {
    return state.mode === "hover" && state.name === name ? CLOSED : state;
}

// Click on a trigger: closes its pinned panel, otherwise pins it (replacing
// whatever was open).
function toggle(state, name, screen) {
    if (state.name === name && state.screen === screen && state.mode === "pinned")
        return CLOSED;
    return open(state, name, screen, "pinned");
}

// Shows a main view of the open pinned panel; its subpanels close.
function setView(state, view) {
    if (state.mode !== "pinned" || !isValidName(view) || state.view === view)
        return state;
    return Object.assign({}, state, { view: view, subpanels: [] });
}

// Opens a subpanel of the open pinned panel. With MAX_SUBPANELS open the
// oldest one closes. One that is already open stays where it is.
function openSubpanel(state, name) {
    if (state.mode !== "pinned" || !isValidName(name) || state.subpanels.includes(name))
        return state;
    return Object.assign({}, state, { subpanels: state.subpanels.concat([name]).slice(-MAX_SUBPANELS) });
}

function closeSubpanel(state, name) {
    if (!state.subpanels.includes(name))
        return state;
    return Object.assign({}, state, { subpanels: state.subpanels.filter(n => n !== name) });
}

function closeSubpanels(state) {
    return state.subpanels.length === 0 ? state : Object.assign({}, state, { subpanels: [] });
}

// Back navigation (Escape, back arrow): the newest subpanel, then the panel.
function back(state) {
    if (state.subpanels.length > 0)
        return closeSubpanel(state, state.subpanels[state.subpanels.length - 1]);
    return CLOSED;
}

// The state after the monitors change from `before` to `after` (names): a
// panel whose monitor was removed closes.
function screensChanged(state, before, after) {
    return screenRemoved(state.screen, before, after) ? CLOSED : state;
}

function screenRemoved(screen, before, after) {
    return screen !== "" && before.includes(screen) && !after.includes(screen);
}

// Checks a confirmation request. Returns { ok, error, dialog }.
function buildDialog(request, id, screen) {
    const r = request !== null && typeof request === "object" ? request : {};
    for (const key of ["title", "confirmText"])
        if (typeof r[key] !== "string" || r[key] === "")
            return { ok: false, error: `missing ${key}`, dialog: null };
    if (!isValidName(screen))
        return { ok: false, error: "no monitor", dialog: null };
    return { ok: true, error: "", dialog: {
        id: id,
        screen: screen,
        title: r.title,
        message: typeof r.message === "string" ? r.message : "",
        confirmText: r.confirmText,
        icon: typeof r.icon === "string" ? r.icon : "warning",
        // A request is destructive unless it says otherwise.
        destructive: r.destructive !== false
    } };
}

// Which button has the focus when the dialog opens.
function defaultChoice(dialog) {
    return dialog !== null && dialog.destructive === false ? "confirm" : "cancel";
}
