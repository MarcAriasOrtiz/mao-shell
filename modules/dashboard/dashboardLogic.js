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
// The main view is a grid of tiles. A tile is { type, size }; sizes are
// "small" (1×1 cells), "wide" (2×1) and "large" (2×2). Each type appears at
// most once and allows only some sizes. The layout is saved as
// `dashboard.tiles` (ConfigService); anything invalid there is dropped here.

const SIZES = {
    small: { w: 1, h: 1 },
    wide: { w: 2, h: 1 },
    large: { w: 2, h: 2 }
};

// Known tile types, in the order "add" offers them: the sizes each allows
// (the first one is its default).
const TILE_TYPES = {
    clock: ["wide", "small", "large"],
    weather: ["wide", "small", "large"],
    calendar: ["large", "wide"],
    performance: ["wide", "small", "large"],
    network: ["wide", "small"],
    devices: ["wide", "small", "large"],
    actions: ["wide", "large"],
    files: ["wide", "large"],
    workspaces: ["wide", "large"]
};

// The layout before the user changes anything: the blocks of the old view.
const DEFAULT_TILES = [
    { type: "clock", size: "wide" },
    { type: "weather", size: "wide" },
    { type: "calendar", size: "large" },
    { type: "performance", size: "wide" },
    { type: "network", size: "wide" },
    { type: "actions", size: "wide" },
    { type: "devices", size: "wide" },
    { type: "files", size: "wide" },
    { type: "workspaces", size: "wide" }
];

function tileTypes() {
    return Object.keys(TILE_TYPES);
}

function sizesOf(type) {
    return (TILE_TYPES[type] ?? []).slice();
}

function defaultTiles() {
    return DEFAULT_TILES.map(t => ({ type: t.type, size: t.size }));
}

// The saved list made safe: known types only, each once, with a size it
// allows (else its default). A value that is not an array gives the default
// layout; an empty array stays empty (the user removed everything).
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
        const sizes = TILE_TYPES[type];
        out.push({ type: type, size: sizes.includes(item.size) ? item.size : sizes[0] });
    }
    return out;
}

// Columns that fit in `width` with cells of at least `minCell` and `gap`
// between them, never fewer than 2 (so wide tiles always fit).
function columnsFor(width, minCell, gap) {
    if (!(width > 0) || !(minCell > 0))
        return 2;
    return Math.max(2, Math.floor((width + Math.max(0, gap)) / (minCell + Math.max(0, gap))));
}

// Places tiles in order, each in the first free spot reading row by row
// (holes left by large tiles are filled by later small ones). Returns
// { tiles: [{ type, size, col, row, w, h }], rows }.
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
        const size = SIZES[tile.size] ?? SIZES.small;
        const w = Math.min(size.w, cols);
        const h = size.h;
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
                out.push({ type: tile.type, size: tile.size, col: c, row: r, w: w, h: h });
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

// The next size the tile's type allows, after its current one.
function nextSize(tile) {
    const sizes = TILE_TYPES[tile?.type] ?? [];
    if (sizes.length === 0)
        return tile?.size ?? "small";
    return sizes[(sizes.indexOf(tile.size) + 1) % sizes.length];
}

function setSize(tiles, index, size) {
    return (tiles ?? []).map((t, i) => i === index && sizesOf(t.type).includes(size) ? { type: t.type, size: size } : t);
}

function removeTile(tiles, index) {
    return (tiles ?? []).filter((_, i) => i !== index);
}

// Types not in the layout, in the order "add" offers them.
function missingTypes(tiles) {
    const shown = (tiles ?? []).map(t => t.type);
    return tileTypes().filter(type => !shown.includes(type));
}

// Adds a missing type at the end, in its default size.
function addTile(tiles, type) {
    const list = (tiles ?? []).slice();
    if (!TILE_TYPES[type] || list.some(t => t.type === type))
        return list;
    list.push({ type: type, size: TILE_TYPES[type][0] });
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

const SIZE_ORDER = ["small", "wide", "large"];

// The tile at `index` one size bigger (step 1) or smaller (step -1) among the
// sizes its type allows; unchanged at either end.
function resizeTile(tiles, index, step) {
    return (tiles ?? []).map((t, i) => {
        if (i !== index)
            return t;
        const allowed = SIZE_ORDER.filter(s => sizesOf(t.type).includes(s));
        const next = allowed[allowed.indexOf(t.size) + (step > 0 ? 1 : -1)];
        return next === undefined ? t : { type: t.type, size: next };
    });
}

// Whether the tile can still grow (step 1) or shrink (step -1).
function canResize(tile, step) {
    const allowed = SIZE_ORDER.filter(s => sizesOf(tile?.type).includes(s));
    return allowed[allowed.indexOf(tile?.size) + (step > 0 ? 1 : -1)] !== undefined;
}
