.pragma library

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
// height in grid cells, within the limits of its type. Each type appears at
// most once. The layout is saved as `dashboard.tiles` (ConfigService);
// anything invalid there is dropped or corrected here. Layouts saved with a
// size name (small 1×1, wide 2×1, large 2×2) are converted.

const LEGACY_SIZES = {
    small: { w: 1, h: 1 },
    wide: { w: 2, h: 1 },
    large: { w: 2, h: 2 }
};

// Known tile types, in the order "add" offers them: smallest and largest
// size in cells, and the size a new tile takes.
const TILE_TYPES = {
    clock: { min: [1, 1], max: [4, 3], add: [2, 1] },
    weather: { min: [1, 1], max: [4, 3], add: [2, 1] },
    calendar: { min: [2, 1], max: [4, 3], add: [2, 2] },
    performance: { min: [1, 1], max: [4, 3], add: [2, 1] },
    network: { min: [1, 1], max: [4, 2], add: [2, 1] },
    devices: { min: [1, 1], max: [4, 3], add: [2, 1] },
    actions: { min: [1, 1], max: [4, 2], add: [2, 1] },
    files: { min: [2, 1], max: [4, 3], add: [2, 1] },
    workspaces: { min: [2, 1], max: [4, 2], add: [2, 1] }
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

function tileTypes() {
    return Object.keys(TILE_TYPES);
}

function limitsOf(type) {
    const t = TILE_TYPES[type];
    return t ? { minW: t.min[0], minH: t.min[1], maxW: t.max[0], maxH: t.max[1] } : null;
}

function defaultTiles() {
    return DEFAULT_TILES.map(t => ({ type: t.type, w: t.w, h: t.h }));
}

// A size kept within the type's limits (whole cells).
function clampSize(type, w, h) {
    const l = limitsOf(type);
    const fit = (v, lo, hi, fallback) => Number.isFinite(v) ? Math.max(lo, Math.min(hi, Math.round(v))) : fallback;
    return { w: fit(w, l.minW, l.maxW, TILE_TYPES[type].add[0]), h: fit(h, l.minH, l.maxH, TILE_TYPES[type].add[1]) };
}

// The saved list made safe: known types only, each once, with a size within
// its limits (an old size name converted, else the size it is added with).
// A value that is not an array gives the default layout; an empty array
// stays empty (the user removed everything).
function normalizeTiles(list) {
    if (!Array.isArray(list))
        return defaultTiles();
    const seen = {};
    const out = [];
    for (const item of list) {
        const type = String(item?.type ?? "");
        if (!TILE_TYPES[type] || seen[type])
            continue;
        seen[type] = true;
        const legacy = LEGACY_SIZES[item.size];
        const size = clampSize(type, item.w ?? legacy?.w, item.h ?? legacy?.h);
        out.push({ type: type, w: size.w, h: size.h });
    }
    return out;
}

// What a tile's content can show: "small" (one cell wide), "wide" (one row,
// wider) or "large" (two or more of each).
function sizeClass(w, h) {
    if (w <= 1)
        return "small";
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

// The tile at `index` with a new size, kept within its limits.
function resizeTile(tiles, index, w, h) {
    return (tiles ?? []).map((t, i) => i === index ? Object.assign({ type: t.type }, clampSize(t.type, w, h)) : t);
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
    list.push({ type: type, w: TILE_TYPES[type].add[0], h: TILE_TYPES[type].add[1] });
    return list;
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
