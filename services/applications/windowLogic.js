.pragma library

// Pure logic of WindowService (P5-009): open windows grouped by application
// for the open applications widget.
//
// A window: { id, appId, title, activated, screens: [monitor names] }.

// The windows shown on a monitor ("" for every monitor).
function onScreen(windows, screen) {
    const list = Array.isArray(windows) ? windows : [];
    return screen === "" ? list : list.filter(w => (w.screens ?? []).includes(screen));
}

// Groups in the order their first window appeared: [{ key, appId, windows,
// active }], one per application when `grouped`, else one per window (key
// "<appId>#<id>"). windows keep their order; active: one of them is focused.
function groups(windows, screen, grouped) {
    const out = [];
    const byKey = {};
    for (const w of onScreen(windows, screen)) {
        const appId = String(w.appId ?? "");
        const key = grouped ? appId : `${appId}#${w.id}`;
        let group = byKey[key];
        if (!group) {
            group = { key: key, appId: appId, windows: [], active: false };
            byKey[key] = group;
            out.push(group);
        }
        group.windows.push({ id: w.id, title: String(w.title ?? ""), activated: w.activated === true });
        group.active = group.active || w.activated === true;
    }
    return out;
}

// The window a click on a group focuses: the one after the focused one,
// else the first. -1 for an empty group.
function nextWindow(group) {
    const windows = group?.windows ?? [];
    if (windows.length === 0)
        return -1;
    const i = windows.findIndex(w => w.activated);
    return windows[i < 0 ? 0 : (i + 1) % windows.length].id;
}

// The application name shown for an appId without a desktop entry.
function fallbackName(appId) {
    const id = String(appId ?? "");
    if (id === "")
        return "";
    const last = id.split(".").pop();
    return last.charAt(0).toUpperCase() + last.slice(1);
}
