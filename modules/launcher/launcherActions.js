.pragma library

// Quick actions and shell features in the launcher's search
// (COMPONENT_SPECS.md §19.6, §19.8). Pure, so it can be unit tested: the
// view gives the services' state and runs the chosen action through them.
//
// state: {
//   session:   [{ name, available }]          (SessionService.actions),
//   dnd:       { available, active },
//   bluetooth: { available, enabled, devices: [{ address, name, connected, paired }] },
//   wifi:      { present, enabled },
//   sinks, sources: [{ name, description, isDefault }],
//   clipboard: { available, recorder }   (ClipboardService),
//   activity:  { profiles: [{ name, icon }], active }   (ActivityService)
// }
// An action is { id, key, params, icon }: id names what to do
// ("session:reboot", "dnd:on", "sink:<node name>", "bt-connect:<address>",
// "open:control"...), key is its translation key (launcher.action.<key>)
// with `params` for it. Only what can be done now is listed: available
// session actions, Wi-Fi only with Wi-Fi hardware, devices that are not the
// current ones, activity profiles other than the active one ("Activity:
// none" while one is on).

const SESSION_ICONS = { suspend: "suspend", logout: "logout", reboot: "reboot", shutdown: "power" };
const OPEN = [
    { id: "open:dashboard", key: "dashboard", icon: "dashboard" },
    { id: "open:control", key: "control", icon: "settings" },
    { id: "open:power-menu", key: "powerMenu", icon: "power" },
    { id: "open:wallpapers", key: "wallpapers", icon: "image" },
    { id: "open:settings", key: "settings", icon: "settings" }
];

function actions(state) {
    const out = [];
    for (const s of state?.session ?? []) {
        if (s?.available && Object.prototype.hasOwnProperty.call(SESSION_ICONS, s.name))
            out.push({ id: `session:${s.name}`, key: s.name, params: {}, icon: SESSION_ICONS[s.name] });
    }
    if (state?.dnd?.available)
        out.push(state.dnd.active ? { id: "dnd:off", key: "dndOff", params: {}, icon: "bell" } : { id: "dnd:on", key: "dndOn", params: {}, icon: "bell-off" });
    const bt = state?.bluetooth;
    if (bt?.available) {
        out.push(bt.enabled ? { id: "bluetooth:off", key: "bluetoothOff", params: {}, icon: "bluetooth-off" } : { id: "bluetooth:on", key: "bluetoothOn", params: {}, icon: "bluetooth" });
        if (bt.enabled) {
            for (const dev of bt.devices ?? []) {
                if (!dev?.paired || typeof dev.address !== "string")
                    continue;
                out.push(dev.connected
                    ? { id: `bt-disconnect:${dev.address}`, key: "btDisconnect", params: { device: dev.name }, icon: "bluetooth" }
                    : { id: `bt-connect:${dev.address}`, key: "btConnect", params: { device: dev.name }, icon: "bluetooth-connected" });
            }
        }
    }
    if (state?.wifi?.present)
        out.push(state.wifi.enabled ? { id: "wifi:off", key: "wifiOff", params: {}, icon: "wifi-off" } : { id: "wifi:on", key: "wifiOn", params: {}, icon: "wifi" });
    for (const s of state?.sinks ?? []) {
        if (!s?.isDefault && typeof s?.name === "string")
            out.push({ id: `sink:${s.name}`, key: "sink", params: { device: s.description || s.name }, icon: "speaker" });
    }
    for (const s of state?.sources ?? []) {
        if (!s?.isDefault && typeof s?.name === "string")
            out.push({ id: `source:${s.name}`, key: "source", params: { device: s.description || s.name }, icon: "mic" });
    }
    const clip = state?.clipboard;
    if (clip?.available) {
        out.push({ id: "clipboard:open", key: "clipboard", params: {}, icon: "clipboard" });
        if (clip.recorder === "mao-shell")
            out.push({ id: "clipboard:pause", key: "clipboardPause", params: {}, icon: "pause" });
        else if (clip.recorder === "paused")
            out.push({ id: "clipboard:resume", key: "clipboardResume", params: {}, icon: "play" });
        out.push({ id: "clipboard:clear", key: "clipboardClear", params: {}, icon: "trash" });
    }
    const activity = state?.activity;
    for (const p of activity?.profiles ?? []) {
        if (typeof p?.name === "string" && p.name !== "" && p.name !== activity.active)
            out.push({ id: `activity:${p.name}`, key: "activity", params: { name: p.name }, icon: typeof p.icon === "string" ? p.icon : "star" });
    }
    if (typeof activity?.active === "string" && activity.active !== "")
        out.push({ id: "activity:", key: "activityNone", params: {}, icon: "close" });
    return out.concat(OPEN.map(o => ({ id: o.id, key: o.key, params: {}, icon: o.icon })));
}

// { kind, target } of an action id: "session:reboot" -> { kind: "session",
// target: "reboot" }. Targets may contain ":" (node names, addresses).
function parse(id) {
    const text = String(id ?? "");
    const i = text.indexOf(":");
    return i < 0 ? { kind: text, target: "" } : { kind: text.slice(0, i), target: text.slice(i + 1) };
}

// Lower case without accents, for comparison.
function normalize(text) {
    return String(text ?? "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();
}

// Searches translated actions [{ ..., name, keywords }]: every word of the
// query must appear in the name or the keywords; names that start with the
// query come first. Queries under two characters find nothing, so the list
// stays for applications.
function search(entries, query, max) {
    const q = normalize(query).trim();
    const words = q.split(/\s+/).filter(w => w !== "");
    if (q.length < 2)
        return [];
    const scored = [];
    (entries ?? []).forEach((e, i) => {
        const name = normalize(e.name);
        const all = `${name} ${normalize(e.keywords)}`;
        if (words.every(w => all.includes(w)))
            scored.push({ e: e, rank: name.startsWith(q) ? 0 : words.every(w => name.includes(w)) ? 1 : 2, i: i });
    });
    scored.sort((a, b) => a.rank - b.rank || a.i - b.i);
    return scored.slice(0, max ?? 4).map(s => s.e);
}
