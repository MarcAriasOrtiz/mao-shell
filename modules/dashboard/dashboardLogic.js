.pragma library

.import "../../components/icons/iconLogic.js" as Icons

// Pure logic of the General Dashboard (COMPONENT_SPECS.md §21.4).

// Quick actions in display order. Each is offered only when its integration
// exists (caps: { lock, screenshot, doNotDisturb, settings, editBars }
// booleans): lock screen comes with Phase 5 and screenshots with P4-022;
// settings (the settings window, P4-019) and editing the bars (Desktop Edit
// Mode, P4-020) are always there. Returns [{ name, icon }].
function quickActions(caps) {
    const all = [
        { name: "lock", icon: "lock" },
        { name: "screenshot", icon: "camera" },
        { name: "screenshotFolder", icon: "folder" },
        { name: "doNotDisturb", icon: "bell-off" },
        { name: "editBars", icon: "edit" },
        { name: "settings", icon: "settings" }
    ];
    return all.filter(a => !!caps?.[a.name]);
}

// Connected Bluetooth devices, at most `max`, with the rest counted:
// { shown: [{ name, icon, battery }], more }.
function connectedDevices(devices, max) {
    const connected = (devices ?? []).filter(d => d && d.connected);
    return { shown: connected.slice(0, max), more: Math.max(0, connected.length - max) };
}

// The primary connection's IPv4 address, else its IPv6 one, else ""
// (NetworkService.primary, with addresses already without prefix).
function address(primary) {
    return String(primary?.ipv4 || primary?.ipv6 || "");
}

// ---- Tile grid (P5-024) ----------------------------------------------------
//
// The main view is a grid of tiles. A tile is { type, w, h }: its width and
// height in grid cells, one of the sizes its type has a design for. Each type appears at
// most once. The layout is saved in its page of `dashboard.pages` (ConfigService);
// anything invalid there is dropped or corrected here. Layouts saved with a
// size name (small 1×1, wide 2×1, large 2×2) are converted.

const LEGACY_SIZES = {
    small: { w: 1, h: 1 },
    wide: { w: 2, h: 1 },
    large: { w: 2, h: 2 }
};

// Types that became part of another one: a saved tile of the old type turns
// into the new one, unless the layout already has it. The open applications
// are shown on the workspaces tile (2026-12-11).
const MERGED_TYPES = {
    openApps: "workspaces"
};

// Known tile types, in the order "add" offers them, with the sizes each one
// has a design for ([w, h] in cells); the first is the size it is added with.
const TILE_TYPES = {
    clock: [[2, 1], [1, 1], [1, 2], [2, 2]],
    weather: [[2, 1], [1, 1], [1, 2], [2, 2], [4, 1]],
    calendar: [[2, 2], [2, 1]],
    performance: [[2, 1], [1, 1], [2, 2], [4, 1]],
    network: [[2, 1], [1, 1]],
    devices: [[2, 1], [1, 1], [2, 2]],
    actions: [[2, 1], [1, 2], [2, 2]],
    files: [[2, 1], [2, 2]],
    workspaces: [[2, 1], [4, 1], [2, 2]],
    audio: [[2, 2], [1, 1], [2, 1], [1, 2], [4, 1]],
    media: [[2, 1], [1, 1], [1, 2], [2, 2], [4, 1]],
    bluetooth: [[2, 1], [1, 1], [2, 2]],
    notifications: [[2, 1], [1, 1], [2, 2], [4, 1]],
    timer: [[2, 1], [1, 1], [2, 2]],
    updates: [[2, 1], [1, 1], [2, 2]],
    clipboard: [[2, 1], [2, 2]],
    favorites: [[2, 1], [4, 1], [2, 2]],
    window: [[2, 1], [4, 1]],
    launcher: [[2, 1], [4, 1]],
    dnd: [[1, 1], [2, 1]],
    keepAwake: [[1, 1], [2, 1]],
    keyboard: [[1, 1], [2, 1]],
    screenshot: [[2, 1], [1, 1]],
    power: [[2, 1], [1, 1], [4, 1]],
    tray: [[2, 1], [1, 1], [4, 1]],
    // Wallust variants of the wallpaper (P5-014).
    palettes: [[2, 1], [4, 1], [2, 2]],
    // Appearance (P5-028).
    profile: [[2, 1], [4, 1], [2, 2]],
    scale: [[2, 2], [4, 1]],
    accessibility: [[2, 1], [1, 1], [2, 2]],
    // Activity profiles (P5-018).
    activity: [[2, 1], [4, 1], [2, 2]],
    // Digital wellbeing (P5-020).
    wellbeing: [[2, 1], [1, 1], [2, 2], [4, 1]],
    // Disk cleanup (P7-001).
    cleanup: [[2, 1], [1, 1], [2, 2]],
    // Control tiles (P5-026).
    toggles: [[4, 1], [2, 2], [2, 1]],
    wifi: [[1, 1], [2, 1]],
    bluetoothPower: [[1, 1], [2, 1]],
    micMute: [[1, 1], [2, 1]],
    gameMode: [[1, 1], [2, 1]],
    brightness: [[2, 1], [4, 1]],
    battery: [[2, 1], [1, 1]],
    settings: [[4, 1], [2, 2], [2, 1]],
    settingsApps: [[2, 1], [4, 1]]
};

// Options a type offers (the tile's gear in edit mode): for each, its
// values; the first is the default.
const TILE_OPTIONS = {
    // Digital or with hands; seconds shown or not.
    clock: { view: ["digital", "analog"], seconds: ["off", "on"] },
    // What goes with the current weather at 1×2 and 4×1: the next hours or
    // the next days (2×2 shows both).
    weather: { forecast: ["hours", "days"] },
    // Bars with the numbers, the numbers alone, or rings; the graph of the
    // last minutes where there is room.
    performance: { view: ["bars", "numbers", "rings"], history: ["on", "off"] },
    // How the sound shows: the volume wheel (with the sound ring), sliders
    // for the output and the microphone, the sound wave, its bars, or the
    // ring alone.
    audio: { view: ["dial", "sliders", "wave", "bars", "ring"] },
    // A plain card, or the cover blurred behind it.
    media: { background: ["plain", "cover"], wave: ["on", "off"] },
    // The connected devices, or every paired one.
    bluetooth: { show: ["connected", "paired"] },
    // Every notification of the history, or only the unread ones.
    notifications: { show: ["all", "unread"] },
    timer: { mode: ["timer", "stopwatch"] },
    // The switch a 1×1 accessibility tile shows.
    accessibility: { toggle: ["highContrast", "reducedMotion", "animations"] }
};

// Options every tile type offers, after its own. `card`: the tile's
// background, as the panel's (the visual profile's cards, ThemeService.cards), filled or transparent.
const COMMON_OPTIONS = {
    card: ["auto", "filled", "transparent"]
};

// The layout before the user changes anything: the blocks of the old view.
const DEFAULT_TILES = [
    { type: "clock", w: 2, h: 1 },
    { type: "weather", w: 2, h: 1 },
    { type: "calendar", w: 2, h: 2 },
    { type: "performance", w: 2, h: 1 },
    { type: "network", w: 2, h: 1 },
    { type: "actions", w: 2, h: 1 },
    { type: "devices", w: 2, h: 1 },
    { type: "files", w: 2, h: 1 },
    { type: "workspaces", w: 2, h: 1 }
];

// The Control page's layout before the user changes anything (P5-026).
const DEFAULT_CONTROL_TILES = [
    { type: "toggles", w: 4, h: 1 },
    { type: "audio", w: 2, h: 2, options: { view: "sliders" } },
    { type: "network", w: 2, h: 1 },
    { type: "bluetooth", w: 2, h: 1 },
    { type: "brightness", w: 2, h: 1 },
    { type: "battery", w: 2, h: 1 },
    { type: "settings", w: 4, h: 1 },
    { type: "settingsApps", w: 2, h: 1 },
    { type: "power", w: 2, h: 1 }
];

// Pages of the dashboard (P5-026): General and Control are built in, can be
// renamed, get another icon and other tiles, but not be deleted; the user's
// own pages can. A page: { id, name, icon, header, tiles }; name "" is the
// built-in name (translated), icon "" the default one.
const BUILT_IN_PAGES = {
    general: { icon: "dashboard", header: true, tiles: DEFAULT_TILES },
    control: { icon: "settings", header: false, tiles: DEFAULT_CONTROL_TILES }
};
const PAGE_ICON = "dashboard";
const PAGE_NAME_MAX = 40;
const PAGES_MAX = 12;

function isBuiltInPage(id) {
    return Object.prototype.hasOwnProperty.call(BUILT_IN_PAGES, id);
}

function copyTiles(list) {
    return list.map(t => {
        const tile = { type: t.type, w: t.w, h: t.h };
        if (t.options)
            tile.options = Object.assign({}, t.options);
        return tile;
    });
}

function defaultPages() {
    return Object.keys(BUILT_IN_PAGES).map(id => ({
        id: id, name: "", icon: "", header: BUILT_IN_PAGES[id].header, tiles: copyTiles(BUILT_IN_PAGES[id].tiles)
    }));
}

// The saved pages made safe: valid ids (lower-case letters, digits and "-",
// each once), names cut to PAGE_NAME_MAX, known icons only, at most
// PAGES_MAX; the built-in pages always there (a missing one comes back at
// its place with its default tiles). A value that is not an array gives the
// default pages. A built-in page without a tiles array gets its default
// tiles; the user's own page an empty one.
function normalizePages(list) {
    if (!Array.isArray(list))
        return defaultPages();
    const out = [];
    const seen = {};
    for (const item of list) {
        const id = String(item?.id ?? "");
        if (!/^[a-z0-9-]{1,24}$/.test(id) || seen[id])
            continue;
        if (out.length >= PAGES_MAX && !isBuiltInPage(id))
            continue;
        seen[id] = true;
        const builtIn = BUILT_IN_PAGES[id];
        const tiles = Array.isArray(item.tiles) ? normalizeTiles(item.tiles) : builtIn ? copyTiles(builtIn.tiles) : [];
        out.push({
            id: id,
            name: String(item.name ?? "").trim().slice(0, PAGE_NAME_MAX),
            icon: Icons.isName(item.icon) ? item.icon : "",
            header: typeof item.header === "boolean" ? item.header : (builtIn?.header ?? false),
            tiles: tiles
        });
    }
    const ids = Object.keys(BUILT_IN_PAGES);
    ids.forEach((id, index) => {
        if (seen[id])
            return;
        const page = defaultPages()[index];
        out.splice(Math.min(index, out.length), 0, page);
    });
    return out;
}

// The icon a page shows: its own, else its default.
function pageIcon(page) {
    if (Icons.isName(page?.icon))
        return page.icon;
    return BUILT_IN_PAGES[page?.id]?.icon ?? PAGE_ICON;
}

// What a page is called: { text } when the user named it, else { key }, the
// translation key of the built-in name ("dashboard.page.untitled" for an
// own page without a name).
function pageTitle(page) {
    const name = String(page?.name ?? "").trim();
    if (name !== "")
        return { text: name, key: "" };
    if (page?.id === "general")
        return { text: "", key: "dashboard.general" };
    if (page?.id === "control")
        return { text: "", key: "control.title" };
    return { text: "", key: "dashboard.page.untitled" };
}

// The first free id "page-<n>".
function newPageId(pages) {
    const used = {};
    for (const p of pages ?? [])
        used[p.id] = true;
    let n = 1;
    while (used[`page-${n}`])
        n++;
    return `page-${n}`;
}

// The pages with a new empty one at the end: { pages, id }; id "" (and the
// pages unchanged) when there are already PAGES_MAX.
function addPage(pages, name, icon) {
    const list = normalizePages(pages);
    if (list.length >= PAGES_MAX)
        return { pages: list, id: "" };
    const id = newPageId(list);
    list.push({ id: id, name: String(name ?? "").trim().slice(0, PAGE_NAME_MAX), icon: Icons.isName(icon) ? icon : "", header: false, tiles: [] });
    return { pages: list, id: id };
}

// The pages without an own page (built-in ones stay).
function removePage(pages, id) {
    const list = normalizePages(pages);
    return isBuiltInPage(id) ? list : list.filter(p => p.id !== id);
}

// The pages with some fields of one changed: { name?, icon?, header?, tiles? }.
function updatePage(pages, id, changes) {
    return normalizePages(normalizePages(pages).map(p => p.id === id ? Object.assign({}, p, changes ?? {}) : p));
}

// The pages with one moved from index `from` to index `to`.
function movePage(pages, from, to) {
    const list = normalizePages(pages);
    if (from < 0 || from >= list.length || to < 0 || to >= list.length || from === to)
        return list;
    const [page] = list.splice(from, 1);
    list.splice(to, 0, page);
    return list;
}

function tileTypes() {
    return Object.keys(TILE_TYPES);
}

// The sizes a type has a design for: [{ w, h }], the add size first.
function sizesOf(type) {
    return (TILE_TYPES[type] ?? []).map(([w, h]) => ({ w: w, h: h }));
}

function defaultTiles() {
    return DEFAULT_TILES.map(t => ({ type: t.type, w: t.w, h: t.h }));
}

// The type's size closest to w×h (a smaller one on a tie); its add size
// when w or h is not a number.
function nearestSize(type, w, h) {
    const sizes = sizesOf(type);
    if (sizes.length === 0)
        return { w: 1, h: 1 };
    if (!Number.isFinite(w) || !Number.isFinite(h))
        return sizes[0];
    let best = sizes[0], bestCost = Infinity;
    for (const s of sizes) {
        const cost = (s.w - w) ** 2 + (s.h - h) ** 2 + s.w * s.h / 1000;
        if (cost < bestCost) {
            best = s;
            bestCost = cost;
        }
    }
    return best;
}

// The next size of the type from `current` in a direction (dw, dh: -1, 0 or
// 1): the closest one that is wider (dw 1), narrower (-1), taller (dh 1) or
// shorter (-1); `current` when there is none.
function stepSize(type, current, dw, dh) {
    const candidates = sizesOf(type).filter(s => (dw > 0 ? s.w > current.w : dw < 0 ? s.w < current.w : true)
        && (dh > 0 ? s.h > current.h : dh < 0 ? s.h < current.h : true)
        && !(s.w === current.w && s.h === current.h));
    if (candidates.length === 0)
        return { w: current.w, h: current.h };
    candidates.sort((p, q) => ((p.w - current.w) ** 2 + (p.h - current.h) ** 2) - ((q.w - current.w) ** 2 + (q.h - current.h) ** 2));
    return candidates[0];
}

// The saved list made safe: known types only, each once, with one of the
// type's sizes (the closest; an old size name converted; else its add size).
// A value that is not an array gives the default layout; an empty array
// stays empty (the user removed everything).
function normalizeTiles(list) {
    if (!Array.isArray(list))
        return defaultTiles();
    const seen = {};
    const out = [];
    for (const item of list) {
        const saved = String(item?.type ?? "");
        const type = MERGED_TYPES[saved] ?? saved;
        if (!TILE_TYPES[type] || seen[type])
            continue;
        seen[type] = true;
        const legacy = LEGACY_SIZES[item.size];
        const size = nearestSize(type, item.w ?? legacy?.w, item.h ?? legacy?.h);
        const tile = { type: type, w: size.w, h: size.h };
        const options = normalizeOptions(type, item.options);
        if (Object.keys(options).length > 0)
            tile.options = options;
        out.push(tile);
    }
    return out;
}

// The options a type offers: { <key>: [values] }, its own then the common
// ones ({} for an unknown type).
function optionsOf(type) {
    if (!TILE_TYPES[type])
        return {};
    return Object.assign({}, TILE_OPTIONS[type] ?? {}, COMMON_OPTIONS);
}

// Whether an option is one every type offers (its labels are shared).
function isCommonOption(key) {
    return Object.prototype.hasOwnProperty.call(COMMON_OPTIONS, key);
}

// The panel's tile background (ThemeService.cards): "filled" unless it
// is "transparent".
function panelBackground(value) {
    return value === "transparent" ? "transparent" : "filled";
}

// The part of the day a greeting is for, from the hour (0-23): "morning"
// from 5, "afternoon" from 12, "evening" from 20, "night" from 0.
function greetingPeriod(hour) {
    const h = Number(hour);
    if (!Number.isFinite(h) || h < 0 || h >= 24)
        return "morning";
    return h < 5 ? "night" : h < 12 ? "morning" : h < 20 ? "afternoon" : "evening";
}

// A number in [0, 1) that is always the same for a tile type: the seed of
// its organic shape, so each tile bends in its own way.
function shapeSeed(type) {
    const text = String(type ?? "");
    let h = 0;
    for (let i = 0; i < text.length; i++)
        h = (h * 31 + text.charCodeAt(i)) % 9973;
    return h / 9973;
}

// Whether a tile's card is filled: its own `card` option, or the panel's
// background when that is "auto".
function cardFilled(tile, background) {
    const card = optionValue(tile, "card");
    return card === "auto" ? panelBackground(background) === "filled" : card === "filled";
}

// A tile's saved options with only known keys and values (others dropped).
function normalizeOptions(type, options) {
    const out = {};
    const schema = optionsOf(type);
    for (const key of Object.keys(schema)) {
        if (schema[key].includes(options?.[key]))
            out[key] = options[key];
    }
    return out;
}

// One option of a tile, its saved value or the default.
function optionValue(tile, key) {
    const values = optionsOf(tile?.type)[key] ?? [];
    return values.includes(tile?.options?.[key]) ? tile.options[key] : (values[0] ?? "");
}

// The tile at `index` with one option changed (an unknown key or value
// leaves it as it is).
function setTileOption(tiles, index, key, value) {
    return (tiles ?? []).map((t, i) => {
        if (i !== index || !(optionsOf(t.type)[key] ?? []).includes(value))
            return t;
        return Object.assign({}, t, { options: Object.assign({}, t.options ?? {}, { [key]: value }) });
    });
}

// What a tile's content can show: "small" (one cell), "tall" (one cell wide,
// taller), "wide" (one row, wider) or "large" (two or more of each).
function sizeClass(w, h) {
    if (w <= 1)
        return h >= 2 ? "tall" : "small";
    return h >= 2 ? "large" : "wide";
}

// Columns that fit in `width` with cells of at least `minCell` and `gap`
// between them, never fewer than 2.
function columnsFor(width, minCell, gap) {
    if (!(width > 0) || !(minCell > 0))
        return 2;
    return Math.max(2, Math.floor((width + Math.max(0, gap)) / (minCell + Math.max(0, gap))));
}

// Places tiles in order, each in the first free spot reading row by row
// (holes left by taller tiles are filled by later smaller ones). Returns
// { tiles: [{ type, w, h, col, row }], rows }; a tile wider than the grid
// takes all of it.
function pack(tiles, columns) {
    const cols = Math.max(1, Math.floor(columns) || 1);
    const used = [];
    const isFree = (c, r, w, h) => {
        if (c + w > cols)
            return false;
        for (let y = r; y < r + h; y++)
            for (let x = c; x < c + w; x++)
                if (used[y]?.[x])
                    return false;
        return true;
    };
    const out = [];
    let rows = 0;
    for (const tile of tiles ?? []) {
        const w = Math.max(1, Math.min(tile.w || 1, cols));
        const h = Math.max(1, tile.h || 1);
        let placed = false;
        for (let r = 0; !placed; r++) {
            for (let c = 0; c + w <= cols; c++) {
                if (!isFree(c, r, w, h))
                    continue;
                for (let y = r; y < r + h; y++) {
                    used[y] = used[y] ?? [];
                    for (let x = c; x < c + w; x++)
                        used[y][x] = true;
                }
                out.push({ type: tile.type, w: w, h: h, col: c, row: r });
                rows = Math.max(rows, r + h);
                placed = true;
                break;
            }
        }
    }
    return { tiles: out, rows: rows };
}

// Editing (new arrays; the input is left as it is).

// Moves the tile at `from` to index `to` (clamped).
function moveTile(tiles, from, to) {
    const list = (tiles ?? []).slice();
    if (from < 0 || from >= list.length)
        return list;
    const [tile] = list.splice(from, 1);
    list.splice(Math.max(0, Math.min(list.length, to)), 0, tile);
    return list;
}

// The tile at `index` with the type's size closest to w×h.
function resizeTile(tiles, index, w, h) {
    return (tiles ?? []).map((t, i) => i === index ? Object.assign({}, t, nearestSize(t.type, w, h)) : t);
}

// Whole cells for a dragged size in px: cells of `cell` px with `gap`
// between them (rounded to the nearest).
function cellsFor(px, cell, gap) {
    return Math.max(1, Math.round((px + gap) / (cell + gap)));
}

function removeTile(tiles, index) {
    return (tiles ?? []).filter((_, i) => i !== index);
}

// Types not in the layout, in the order "add" offers them.
function missingTypes(tiles) {
    const shown = (tiles ?? []).map(t => t.type);
    return tileTypes().filter(type => !shown.includes(type));
}

// Adds a missing type at the end, in the size it is added with.
function addTile(tiles, type) {
    const list = (tiles ?? []).slice();
    if (!TILE_TYPES[type] || list.some(t => t.type === type))
        return list;
    list.push(Object.assign({ type: type }, sizesOf(type)[0]));
    return list;
}

// The activity tile's choices (P5-018): "None" ("") first, then the
// profiles' names in their order, at most `max` in all; the active one is
// always among them, in place of the last that would fit.
function activityChoices(names, active, max) {
    const all = [""].concat((names ?? []).filter(n => typeof n === "string" && n !== ""));
    const room = Math.max(1, max);
    const out = all.slice(0, room);
    if (active !== "" && all.includes(active) && !out.includes(active))
        out[room - 1] = active;
    return out;
}

// ---- Panel geometry (P5-024 step 2) ------------------------------------------

// Main view size when the user has not set one, and the subpanel width (room
// for the bar dashboards: 380 px of content).
const MAIN_WIDTH = 720;
const MAIN_HEIGHT = 640;
const MIN_WIDTH = 480;
const MIN_HEIGHT = 360;
const SUBPANEL_WIDTH = 412;

// The main view's size: the saved one (0 = the default), kept between the
// minimum and the room the monitor gives ({ width, height } available).
function mainSize(saved, room) {
    const clamp = (v, lo, hi) => Math.max(Math.min(lo, hi), Math.min(hi, v));
    const w = saved?.width > 0 ? saved.width : MAIN_WIDTH;
    const h = saved?.height > 0 ? saved.height : MAIN_HEIGHT;
    return { width: Math.round(clamp(w, MIN_WIDTH, Math.max(0, room.width))), height: Math.round(clamp(h, MIN_HEIGHT, Math.max(0, room.height))) };
}

// Main view and subpanels side by side inside the panel. Subpanels go on the
// side away from the bar ("left" when the bar is on the right), as many as fit
// in maxWidth; the newer ones then cover the older, and with no room at all
// they cover the main view's far side.
// Returns { width, mainX, subpanels: [x] }.
function panelLayout(mainWidth, subWidth, gap, count, maxWidth, side) {
    const sub = Math.min(subWidth, mainWidth);
    const width = Math.max(mainWidth, Math.min(maxWidth, mainWidth + count * (sub + gap)));
    const slots = Math.floor((width - mainWidth) / (sub + gap));
    const left = side !== "right";
    const mainX = left ? width - mainWidth : 0;
    const subpanels = [];
    for (let i = 0; i < count; i++) {
        const slot = Math.min(i, slots - 1);
        if (slots <= 0)
            subpanels.push(left ? 0 : width - sub);
        else
            subpanels.push(left ? mainX - (slot + 1) * (sub + gap) : mainWidth + gap + slot * (sub + gap));
    }
    return { width: width, mainX: mainX, subWidth: sub, subpanels: subpanels };
}
