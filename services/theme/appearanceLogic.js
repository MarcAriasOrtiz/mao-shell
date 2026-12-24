.pragma library

// Visual profiles (P5-013, COMPONENT_SPECS.md §28.1, §8.4): a profile sets
// the surfaces' materials, the density and the motion together. The
// configuration keeps `appearance` = { profile, custom }: the chosen profile
// and the user's own values, which stay while another profile is chosen.
// Pure, so it can be unit tested.
//
// Details (DETAILS):
//   opacity  50-100: the bars' and their panels' surface opacity, in %;
//   blur     the compositor's blur behind them;
//   cards    "filled" | "transparent": the dashboard's tile cards;
//   density  "comfortable" | "compact": spacing and bar thickness;
//   motion   "full" | "quick" (shorter animations) | "reduced".
// themeLogic.buildTokens turns them into tokens.

const PROFILE_IDS = ["minimal", "glass", "balanced", "compact", "custom"];

const PROFILES = {
    minimal: { opacity: 100, blur: false, cards: "transparent", density: "comfortable", motion: "reduced" },
    glass: { opacity: 60, blur: true, cards: "transparent", density: "comfortable", motion: "full" },
    balanced: { opacity: 88, blur: true, cards: "filled", density: "comfortable", motion: "full" },
    compact: { opacity: 88, blur: true, cards: "filled", density: "compact", motion: "quick" }
};

const DEFAULT_PROFILE = "balanced";

const DETAILS = {
    opacity: { kind: "number", min: 50, max: 100 },
    blur: { kind: "boolean" },
    cards: { kind: "choice", options: ["filled", "transparent"] },
    density: { kind: "choice", options: ["comfortable", "compact"] },
    motion: { kind: "choice", options: ["full", "quick", "reduced"] }
};

// A detail's value checked: the value (a number rounded into its range), or
// undefined when it is not valid.
function checkDetail(key, value) {
    const d = DETAILS[key];
    if (d === undefined)
        return undefined;
    if (d.kind === "number") {
        if (typeof value !== "number" || !Number.isFinite(value))
            return undefined;
        return Math.round(Math.min(d.max, Math.max(d.min, value)));
    }
    if (d.kind === "boolean")
        return typeof value === "boolean" ? value : undefined;
    return d.options.includes(value) ? value : undefined;
}

function profileOf(appearance) {
    const id = appearance?.profile;
    return PROFILE_IDS.includes(id) ? id : DEFAULT_PROFILE;
}

// The custom values: the user's, each one checked, the default profile's for
// the missing or invalid ones.
function customValues(appearance) {
    const out = {};
    for (const key of Object.keys(DETAILS)) {
        const v = checkDetail(key, appearance?.custom?.[key]);
        out[key] = v === undefined ? PROFILES[DEFAULT_PROFILE][key] : v;
    }
    return out;
}

// The values in effect: the chosen profile's, or the custom ones.
function effective(appearance) {
    const id = profileOf(appearance);
    return id === "custom" ? customValues(appearance) : Object.assign({}, PROFILES[id]);
}

// The new `appearance` after the user changes one detail: Custom, with the
// values in effect and that change. null when the key or value is invalid.
function customize(appearance, key, value) {
    const v = checkDetail(key, value);
    if (v === undefined)
        return null;
    const custom = effective(appearance);
    custom[key] = v;
    return { profile: "custom", custom: custom };
}

// The new `appearance` with another profile; the custom values stay. null
// for an unknown profile.
function choose(appearance, profile) {
    if (!PROFILE_IDS.includes(profile))
        return null;
    return { profile: profile, custom: customValues(appearance) };
}

// Configuration migration 3 -> 4: `dashboard.background` moves into
// `appearance`. A transparent background becomes Custom with transparent
// cards; filled (or missing) is Balanced, as before.
function fromDashboardBackground(user) {
    const out = JSON.parse(JSON.stringify(user ?? {}));
    const dash = out.dashboard;
    if (dash === null || typeof dash !== "object" || Array.isArray(dash) || !("background" in dash))
        return out;
    const background = dash.background;
    delete dash.background;
    if (background === "transparent" && out.appearance === undefined) {
        const custom = Object.assign({}, PROFILES[DEFAULT_PROFILE], { cards: "transparent" });
        out.appearance = { profile: "custom", custom: custom };
    }
    return out;
}
