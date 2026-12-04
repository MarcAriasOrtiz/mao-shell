.pragma library

// Global shortcuts registered by mao-shell with Hyprland's global shortcuts
// protocol (appid "mao-shell"). Pure data and helpers, so they can be tested.
//
// Each entry is { name, description, action, panel }:
//   action "togglePanel" toggles the panel `panel` (a widget id) on the
//   focused monitor; action "closePanel" closes the open panel; action
//   "openSettings" opens the settings window.
// The user binds them in Hyprland, for example
//   hl.bind("SUPER + C", hl.dsp.global("mao-shell:panel-clock"))
// mao-shell never adds binds to the user's configuration itself.

const APP_ID = "mao-shell";

const SHORTCUTS = [
    { name: "panel-clock", description: "Toggle the clock panel", action: "togglePanel", panel: "clock" },
    { name: "launcher", description: "Toggle the launcher", action: "togglePanel", panel: "launcher" },
    { name: "power-menu", description: "Toggle the power menu", action: "togglePanel", panel: "power-menu" },
    { name: "dashboard", description: "Toggle the General Dashboard", action: "togglePanel", panel: "dashboard" },
    { name: "panel-close", description: "Close the open panel", action: "closePanel", panel: "" },
    { name: "settings", description: "Open the settings window", action: "openSettings", panel: "" }
];

const ACTIONS = ["togglePanel", "closePanel", "openSettings"];

// "" when the entry is valid, otherwise the reason.
function validate(entry) {
    if (entry === null || typeof entry !== "object")
        return "shortcut must be an object";
    if (typeof entry.name !== "string" || !/^[a-z][a-z0-9-]*$/.test(entry.name))
        return `invalid shortcut name "${entry.name}"`;
    if (typeof entry.description !== "string" || entry.description === "")
        return `shortcut "${entry.name}": missing description`;
    if (!ACTIONS.includes(entry.action))
        return `shortcut "${entry.name}": unknown action "${entry.action}"`;
    if (entry.action === "togglePanel" && (typeof entry.panel !== "string" || entry.panel === ""))
        return `shortcut "${entry.name}": togglePanel needs a panel`;
    return "";
}

// The full Hyprland name used in binds ("mao-shell:panel-clock").
function qualifiedName(entry) {
    return `${APP_ID}:${entry.name}`;
}
