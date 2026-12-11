.pragma library

// Workspace model logic for HyprlandService. Pure, so it can be unit tested.
//
// Input workspaces are plain snapshots of Quickshell.Hyprland workspaces:
//   { id, name, monitor, active, focused, urgent, windows }
// (monitor is the monitor name, windows the number of windows on it).
//
// A monitor's model lists, in order:
//   1. its normal workspaces, plus empty slots for the ids 1..minimum, and
//      for the gaps below its highest id up to MAX_SLOTS, that do not exist on
//      any monitor, so empty workspaces can be shown and switched to. Higher
//      ids are listed without filling the gap before them;
//   2. its special workspaces (named "special:<name>"), after the normal ones.
// Entries: { key, id, name, label, special, active, focused, occupied,
//            urgent, exists }.

const SPECIAL_PREFIX = "special:";
const MAX_ID = 100;
const MAX_SLOTS = 20;
const SPECIAL_NAME = /^[A-Za-z0-9_-]{1,32}$/;

function isSpecial(ws) {
    return typeof ws.name === "string" && ws.name.startsWith(SPECIAL_PREFIX);
}

function specialName(name) {
    return typeof name === "string" && name.startsWith(SPECIAL_PREFIX) ? name.slice(SPECIAL_PREFIX.length) : "";
}

function isValidId(id) {
    return Number.isInteger(id) && id >= 1 && id <= MAX_ID;
}

function isValidSpecialName(name) {
    return typeof name === "string" && SPECIAL_NAME.test(name);
}

function entry(ws, activeSpecial) {
    const special = isSpecial(ws);
    const short = special ? specialName(ws.name) : "";
    return {
        key: special ? ws.name : `id:${ws.id}`,
        id: ws.id,
        name: ws.name,
        label: special ? short : (ws.name !== "" && ws.name !== String(ws.id) ? ws.name : String(ws.id)),
        special: special,
        active: special ? activeSpecial === ws.name : ws.active === true,
        focused: ws.focused === true,
        occupied: (ws.windows || 0) > 0,
        urgent: ws.urgent === true,
        exists: true
    };
}

function emptySlot(id) {
    return {
        key: `id:${id}`, id: id, name: String(id), label: String(id),
        special: false, active: false, focused: false, occupied: false, urgent: false, exists: false
    };
}

// The model for one monitor. `activeSpecial` is the full name of the special
// workspace open on that monitor ("" when none). `minimum` is how many
// numbered slots to show at least (0 shows existing workspaces only).
function forMonitor(workspaces, monitor, activeSpecial, minimum) {
    const list = Array.isArray(workspaces) ? workspaces.filter(ws => ws && typeof ws === "object") : [];
    const own = list.filter(ws => ws.monitor === monitor);
    const normal = own.filter(ws => !isSpecial(ws) && Number.isInteger(ws.id)).sort((a, b) => a.id - b.id);
    const specials = own.filter(ws => isSpecial(ws)).sort((a, b) => a.name < b.name ? -1 : a.name > b.name ? 1 : 0);

    const taken = new Set(list.filter(ws => !isSpecial(ws)).map(ws => ws.id));
    const highest = normal.filter(ws => ws.id <= MAX_SLOTS).reduce((max, ws) => Math.max(max, ws.id), 0);
    const upTo = Math.min(Math.max(Math.floor(minimum) || 0, highest), MAX_SLOTS);

    const result = [];
    for (let id = 1; id <= upTo; id++) {
        const ws = normal.find(w => w.id === id);
        if (ws)
            result.push(entry(ws, activeSpecial));
        else if (!taken.has(id))
            result.push(emptySlot(id));
    }
    // Named or out-of-range normal workspaces (for example negative ids or
    // ids above the slots) keep their place after the numbered ones.
    for (const ws of normal) {
        if (ws.id < 1 || ws.id > upTo)
            result.push(entry(ws, activeSpecial));
    }
    for (const ws of specials)
        result.push(entry(ws, activeSpecial));
    return result;
}

// The workspace `steps` places after the active one among a monitor's
// numbered entries (forMonitor), for the mouse wheel (P5-003): negative goes
// back. Stops at the first and last entries; null when nothing would change
// or no numbered workspace is active.
function neighbour(entries, steps) {
    const numbered = (Array.isArray(entries) ? entries : []).filter(e => e && !e.special);
    const at = numbered.findIndex(e => e.active);
    if (at < 0 || !Number.isInteger(steps) || steps === 0)
        return null;
    const to = Math.max(0, Math.min(numbered.length - 1, at + steps));
    return to === at ? null : numbered[to];
}

// Parses the data of Hyprland's "activespecial" event: "<workspace>,<monitor>",
// where the workspace is "" when the special workspace was closed.
// Returns { monitor, name } or null when malformed.
function parseActiveSpecial(data) {
    if (typeof data !== "string")
        return null;
    const comma = data.lastIndexOf(",");
    if (comma < 0)
        return null;
    const name = data.slice(0, comma);
    const monitor = data.slice(comma + 1);
    if (monitor === "" || (name !== "" && !name.startsWith(SPECIAL_PREFIX)))
        return null;
    return { monitor: monitor, name: name };
}

// The Hyprland dispatch that switches to `target` ({ id, name, special }), or
// "" when the target is invalid. Values are validated before they are put in
// the command, which is Lua code when Hyprland uses its Lua configuration.
function focusDispatch(target, usingLua) {
    if (!target || typeof target !== "object")
        return "";
    if (target.special) {
        const name = specialName(target.name);
        if (!isValidSpecialName(name))
            return "";
        return usingLua ? `hl.dsp.workspace.toggle_special("${name}")` : `togglespecialworkspace ${name}`;
    }
    if (!isValidId(target.id))
        return "";
    return usingLua ? `hl.dsp.focus({ workspace = ${target.id} })` : `workspace ${target.id}`;
}

// Dispatch that focuses a window by its Hyprland address ("0x55…" or without
// the prefix), "" for an invalid one. Activation requests from other clients
// are ignored by default (misc:focus_on_activate), so mao-shell focuses
// windows itself.
function focusWindowDispatch(address, usingLua) {
    const hex = String(address ?? "").replace(/^0x/i, "");
    if (!/^[0-9a-f]{1,16}$/i.test(hex))
        return "";
    return usingLua ? `hl.dsp.focus({ window = "address:0x${hex}" })` : `focuswindow address:0x${hex}`;
}

// The applications on each workspace, for the dashboard's workspaces tile
// (P5-024): `windows` is [{ workspace (id), address, appId, activated }];
// returns { <workspace id>: [{ appId, addresses, active, focused (index of
// the focused window, -1) }] }, one entry per application in the order its first window appears. Windows without a
// workspace or an address are left out.
function appsByWorkspace(windows) {
    const out = {};
    for (const w of Array.isArray(windows) ? windows : []) {
        if (!w || !Number.isInteger(w.workspace) || String(w.address ?? "") === "")
            continue;
        const list = out[w.workspace] ?? (out[w.workspace] = []);
        const appId = String(w.appId ?? "");
        let app = list.find(a => a.appId === appId);
        if (!app) {
            app = { appId: appId, addresses: [], active: false, focused: -1 };
            list.push(app);
        }
        if (w.activated === true) {
            app.active = true;
            app.focused = app.addresses.length;
        }
        app.addresses.push(String(w.address));
    }
    return out;
}

// The window a click on an application of a workspace focuses: the one after
// the focused one, else its first; "" without windows.
function nextAddress(app) {
    const addresses = app?.addresses ?? [];
    if (addresses.length === 0)
        return "";
    const at = Number.isInteger(app.focused) ? app.focused : -1;
    return addresses[at < 0 ? 0 : (at + 1) % addresses.length];
}
