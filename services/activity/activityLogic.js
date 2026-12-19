.pragma library
.import "../wallpaper/wallpaperLogic.js" as Wallpaper

// Activity profiles and their rules (COMPONENT_SPECS.md §28.3-28.4,
// P5-018). Pure, so it can be unit tested. Nothing here applies anything.
//
// A profile: {
//   name:    1..40 characters, unique (case ignored),
//   icon:    one of mao-shell's icons (checked by the caller's list),
//   visual:  "" (leave as it is) or a visual profile id,
//   layout:  "" or the name of a bar layout profile,
//   palette: "" or a palette variant id ("normal", "intense"...),
//   dnd:     "", "on" or "off",
//   action:  "" or the keyword of a launcher action, run when switched on
// }
// A rule: { app, profile, restore, enabled }: while an application whose id
// matches `app` is open, `profile` is switched on; with `restore`, the
// profile from before comes back when it closes. Rules are off unless
// `enabled` is true; the first rule in the list wins.

const MAX_PROFILES = 20;
const MAX_RULES = 30;
const MAX_NAME = 40;
const VISUALS = ["minimal", "glass", "balanced", "compact"];
const DND = ["on", "off"];
const PALETTES = Wallpaper.VARIANTS.map(v => v.id);
const KEYWORD = /^[a-z0-9][a-z0-9-]{0,31}$/;
const APP = /^[^\u0000-\u001f]{1,200}$/;

function text(value, max) {
    return typeof value === "string" ? value.trim().slice(0, max) : "";
}

function sameName(a, b) {
    return String(a ?? "").trim().toLowerCase() === String(b ?? "").trim().toLowerCase();
}

// { profile, error }: a profile cleaned up, or null and the translation key
// of why. `icons`: the icon names allowed.
function checkProfile(raw, icons) {
    const p = raw !== null && typeof raw === "object" ? raw : {};
    const name = text(p.name, MAX_NAME + 1);
    if (name === "" || name.length > MAX_NAME)
        return { profile: null, error: "activity.error.name" };
    const part = (value, allowed) => value === undefined || value === "" ? "" : allowed(value) ? value : null;
    const visual = part(p.visual, v => VISUALS.includes(v));
    const layout = part(p.layout, v => typeof v === "string" && v.trim() !== "" && v.length <= 64);
    const palette = part(p.palette, v => PALETTES.includes(v));
    const dnd = part(p.dnd, v => DND.includes(v));
    const action = part(p.action, v => typeof v === "string" && KEYWORD.test(v));
    if ([visual, layout, palette, dnd, action].includes(null))
        return { profile: null, error: "activity.error.part" };
    return { profile: {
        name: name,
        icon: typeof p.icon === "string" && (icons ?? []).includes(p.icon) ? p.icon : "star",
        visual: visual, layout: layout, palette: palette, dnd: dnd, action: action
    }, error: "" };
}

// The valid profiles of `activity.profiles` (an invalid or repeated one is
// left out) and why the others were left out.
function profilesOf(list, icons) {
    const profiles = [], errors = [];
    for (const raw of Array.isArray(list) ? list : []) {
        if (profiles.length >= MAX_PROFILES)
            break;
        const c = checkProfile(raw, icons);
        if (c.profile === null)
            errors.push(`profile "${raw?.name ?? ""}": ${c.error}`);
        else if (profiles.some(p => sameName(p.name, c.profile.name)))
            errors.push(`profile "${c.profile.name}": repeated`);
        else
            profiles.push(c.profile);
    }
    return { profiles: profiles, errors: errors };
}

// The settings' check of a whole list of profiles: { value, error }.
function checkProfiles(list, icons) {
    if (!Array.isArray(list) || list.length > MAX_PROFILES)
        return { value: list, error: "settings.error.type" };
    const out = [];
    for (const raw of list) {
        const c = checkProfile(raw, icons);
        if (c.profile === null)
            return { value: list, error: c.error };
        if (out.some(p => sameName(p.name, c.profile.name)))
            return { value: list, error: "activity.error.taken" };
        out.push(c.profile);
    }
    return { value: out, error: "" };
}

function checkRule(raw) {
    const r = raw !== null && typeof raw === "object" ? raw : {};
    const app = text(r.app, 201);
    if (!APP.test(app) || app.length > 200)
        return { rule: null, error: "activity.error.app" };
    const profile = text(r.profile, MAX_NAME + 1);
    if (profile === "" || profile.length > MAX_NAME)
        return { rule: null, error: "activity.error.ruleProfile" };
    return { rule: { app: app, profile: profile, restore: r.restore !== false, enabled: r.enabled === true }, error: "" };
}

// The settings' check of a whole list of rules: { value, error }. A rule may
// name a profile that does not exist (yet): it does nothing.
function checkRules(list) {
    if (!Array.isArray(list) || list.length > MAX_RULES)
        return { value: list, error: "settings.error.type" };
    const out = [];
    for (const raw of list) {
        const c = checkRule(raw);
        if (c.rule === null)
            return { value: list, error: c.error };
        out.push(c.rule);
    }
    return { value: out, error: "" };
}

// The rules that can act: valid, on, for a profile that exists.
function activeRules(list, profiles) {
    return (Array.isArray(list) ? list : []).map(r => checkRule(r).rule)
        .filter(r => r !== null && r.enabled && (profiles ?? []).some(p => sameName(p.name, r.profile)));
}

// Lower case, without ".desktop".
function appKey(id) {
    return String(id ?? "").trim().toLowerCase().replace(/\.desktop$/, "");
}

// Whether a window's application id is the rule's application: the same id,
// or the last part of a reverse-domain id ("org.mozilla.firefox" and
// "firefox").
function matches(ruleApp, appId) {
    const a = appKey(ruleApp), b = appKey(appId);
    if (a === "" || b === "")
        return false;
    const last = s => s.slice(s.lastIndexOf(".") + 1);
    return a === b || last(a) === b || a === last(b);
}

// The first active rule whose application is open, or null.
function ruleInCharge(rules, appIds) {
    return (rules ?? []).find(r => (appIds ?? []).some(id => matches(r.app, id))) ?? null;
}

function ruleKey(rule) {
    return rule === null ? "" : `${appKey(rule.app)}\u0000${rule.profile.toLowerCase()}`;
}

// The automatic switching, one step: given the state kept between steps
// ({ rule, back, restore }: the rule in charge, the profile to go back to,
// whether to), the active rules, the open applications' ids and the active
// profile ("" for none), returns { switchTo, state }: switchTo is a profile
// name, "" for none, or null for no change.
function step(state, rules, appIds, active) {
    const s = state ?? initialState();
    const rule = ruleInCharge(rules, appIds);
    const key = ruleKey(rule);
    if (rule !== null) {
        if (key === s.rule)
            return { switchTo: null, state: s };
        const back = s.rule === "" ? active : s.back;
        return {
            switchTo: sameName(rule.profile, active) ? null : rule.profile,
            state: { rule: key, back: back, restore: rule.restore }
        };
    }
    if (s.rule === "")
        return { switchTo: null, state: s };
    const switchTo = s.restore && s.back !== null && !sameName(s.back, active) ? s.back : null;
    return { switchTo: switchTo, state: initialState() };
}

function initialState() {
    return { rule: "", back: null, restore: false };
}

// After a manual switch: the rule in charge keeps quiet until it ends, and
// nothing comes back then.
function manual(state) {
    const s = state ?? initialState();
    return s.rule === "" ? s : { rule: s.rule, back: null, restore: false };
}

// Which parts to put back for "None": those of `before` that differ from
// `now` ({ visual, layout, palette, dnd }; "" in `before` is left alone).
function restoreParts(before, now) {
    const out = {};
    for (const k of ["visual", "layout", "palette", "dnd"]) {
        const v = before?.[k] ?? "";
        if (v !== "" && v !== (now?.[k] ?? ""))
            out[k] = v;
    }
    return out;
}

// A name not used by another profile: `base`, else "base 2", "base 3"...
function freeName(profiles, base) {
    const start = text(base, MAX_NAME) || "Profile";
    let name = start, n = 2;
    while ((profiles ?? []).some(p => sameName(p.name, name)))
        name = `${start.slice(0, MAX_NAME - 4)} ${n++}`;
    return name;
}

// Renames a profile everywhere it is named: { profiles, rules, active,
// error }.
function rename(profiles, rules, active, from, to) {
    const name = text(to, MAX_NAME + 1);
    if (name === "" || name.length > MAX_NAME)
        return { error: "activity.error.name" };
    if ((profiles ?? []).some(p => !sameName(p.name, from) && sameName(p.name, name)))
        return { error: "activity.error.taken" };
    return {
        error: "",
        profiles: (profiles ?? []).map(p => sameName(p.name, from) ? Object.assign({}, p, { name: name }) : p),
        rules: (Array.isArray(rules) ? rules : []).map(r => sameName(r?.profile, from) ? Object.assign({}, r, { profile: name }) : r),
        active: sameName(active, from) ? name : active
    };
}
