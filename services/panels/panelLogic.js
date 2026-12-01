.pragma library

// Panel state logic for PanelService. Pure, so it can be unit tested.
//
// The state is { name, screen, mode }: the open panel's name (the widget id
// that owns it), the monitor it is open on and its mode:
//   "hover"  - contextual: opened by hovering its trigger, information only,
//              closed when the pointer leaves trigger and panel;
//   "pinned" - opened by a click or IPC; takes keyboard focus and closes with
//              Escape, a click outside or the trigger again.
// One panel is open at a time. A hover panel never replaces a pinned one.

const CLOSED = Object.freeze({ name: "", screen: "", mode: "" });
const MODES = ["hover", "pinned"];
const NAME_PATTERN = /^[A-Za-z0-9_.@-]{1,64}$/;

function isValidName(value) {
    return typeof value === "string" && NAME_PATTERN.test(value);
}

function same(a, b) {
    return a.name === b.name && a.screen === b.screen && a.mode === b.mode;
}

// Returns the new state. Invalid input leaves the state unchanged.
function open(state, name, screen, mode) {
    if (!isValidName(name) || !isValidName(screen) || !MODES.includes(mode))
        return state;
    if (mode === "hover" && state.mode === "pinned")
        return state;
    return { name: name, screen: screen, mode: mode };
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
