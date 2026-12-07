.pragma library

// Pure logic of KeyboardLayoutService (P5-008): the keyboard layouts from
// `hyprctl -j devices` and the command that switches to the next one.

// { keyboard, layouts: [{ code, variant, label }], index, keymap } of the
// main keyboard (else the first one), or null when the output is not usable.
function parseDevices(text) {
    let data;
    try {
        data = JSON.parse(String(text));
    } catch (e) {
        return null;
    }
    const keyboards = Array.isArray(data?.keyboards) ? data.keyboards.filter(k => k && typeof k === "object") : [];
    if (keyboards.length === 0)
        return null;
    const main = keyboards.find(k => k.main === true) ?? keyboards[0];
    const codes = String(main.layout ?? "").split(",").map(s => s.trim());
    const variants = String(main.variant ?? "").split(",").map(s => s.trim());
    const layouts = codes.filter(code => code !== "").map((code, i) => ({ code: code, variant: variants[i] ?? "" }));
    if (layouts.length === 0)
        return null;
    for (const layout of layouts) {
        const same = layouts.filter(l => l.code === layout.code).length > 1;
        layout.label = layout.code.toUpperCase() + (same && layout.variant !== "" ? ` ${layout.variant}` : "");
    }
    const index = Number.isInteger(main.active_layout_index) && main.active_layout_index >= 0
        && main.active_layout_index < layouts.length ? main.active_layout_index : 0;
    return {
        keyboard: String(main.name ?? ""),
        layouts: layouts,
        index: index,
        keymap: String(main.active_keymap ?? "")
    };
}

// Next layout on every keyboard, so they stay together.
function switchCommand() {
    return ["hyprctl", "switchxkblayout", "all", "next"];
}

// Hyprland events after which the layouts are read again.
function refreshesOn(eventName) {
    return eventName === "activelayout" || eventName === "configreloaded";
}
