.pragma library

// Bar visibility logic (COMPONENT_SPECS.md §5.2). Pure, so it can be unit
// tested.
//
// Modes, per bar (`bars.<edge>.visibility`):
//   "always"   - visible and reserving its space (default);
//   "autohide" - reserves no space; shows a thin indicator line and reveals
//                the bar while the pointer is on it;
//   "hidden"   - not shown, reserves no space, takes no input.

const MODES = ["always", "autohide", "hidden"];
const DEFAULT_MODE = "always";
// How long an auto-hide bar stays revealed after the pointer leaves it.
const HIDE_DELAY_MS = 700;
// Tolerance before a hover panel closes once the pointer has left both its
// trigger and the panel (COMPONENT_SPECS.md §7.2).
const PANEL_CLOSE_DELAY_MS = 300;

// Returns { mode, error }; an invalid value falls back to the default.
function visibilityMode(value) {
    if (value === undefined)
        return { mode: DEFAULT_MODE, error: "" };
    if (!MODES.includes(value))
        return { mode: DEFAULT_MODE, error: `invalid visibility ${JSON.stringify(value)}, using "${DEFAULT_MODE}"` };
    return { mode: value, error: "" };
}

// The bar's thickness on screen for a mode and reveal state.
function shownThickness(mode, revealed, full, indicator) {
    if (mode === "always")
        return full;
    if (mode === "hidden")
        return 0;
    return revealed ? full : indicator;
}

// Space reserved from normal windows: only "always" bars reserve.
function reservedThickness(mode, full) {
    return mode === "always" ? full : 0;
}

// Position of a panel along one axis: centred on `center`, kept inside
// [min, max]. When the room is smaller than the panel it starts at min.
function place(center, size, min, max) {
    if (max - min <= size)
        return min;
    return Math.min(Math.max(center - size / 2, min), max - size);
}

// Radius of an inner frame corner where two bars meet, given the thickness
// each shows (a, b) and their full thickness. It scales with the less shown
// bar, so a missing bar leaves no corner piece, a retracted auto-hide bar
// leaves only a hint of one, and the corner grows smoothly as the bar slides in.
function cornerRadius(a, fullA, b, fullB, radius) {
    if (!(fullA > 0 && fullB > 0))
        return 0;
    const ratio = Math.min(Math.max(a / fullA, 0), Math.max(b / fullB, 0), 1);
    return radius * ratio;
}

// Hover bulge and bar lens (P5-002, COMPONENT_SPECS.md §5.4), from the
// settings `bars.hover.*` (percentages, Settings → Animations): `swell` (how
// far the frame's edge swells), `lift` and `zoom` (how far the icons and
// characters next to the pointer rise and grow) and `width` (how wide it all
// spreads, 100 = normal). Nothing moves below the full motion level.
const HOVER_DEFAULTS = { swell: 50, lift: 35, zoom: 30, width: 100 };
const HOVER_LIMITS = { swell: [0, 100], lift: [0, 100], zoom: [0, 100], width: [50, 200] };
// What 100 % means: px of swelling, half width (px), px of lift, extra scale.
const HOVER_FULL = { amplitude: 14, half: 72, lift: 6, zoom: 0.3 };
// The lens spreads wider than the swelling, so the change is gradual.
const LENS_SPREAD = 1.5;

function hoverSetting(hover, key) {
    const v = hover?.[key];
    const [min, max] = HOVER_LIMITS[key];
    return typeof v === "number" && isFinite(v) ? Math.min(max, Math.max(min, v)) : HOVER_DEFAULTS[key];
}

// { amplitude, half, lift, zoom, lensHalf, on } for the settings and motion
// level; `on` is false when nothing would move.
function bulge(hover, motion) {
    const half = HOVER_FULL.half * hoverSetting(hover, "width") / 100;
    const size = {
        amplitude: HOVER_FULL.amplitude * hoverSetting(hover, "swell") / 100,
        half: half,
        lift: HOVER_FULL.lift * hoverSetting(hover, "lift") / 100,
        zoom: HOVER_FULL.zoom * hoverSetting(hover, "zoom") / 100,
        lensHalf: half * LENS_SPREAD
    };
    size.on = motion === "full" && (size.amplitude > 0 || size.lift > 0 || size.zoom > 0);
    if (!size.on)
        return { amplitude: 0, half: half, lift: 0, zoom: 0, lensHalf: size.lensHalf, on: false };
    return size;
}

// The desktop hole's border as one closed path, clockwise from the end of
// the top-left corner: straight edges and corner arcs, each with its length
// and the normal pointing into the desktop. rect { x, y, width, height },
// radii { tl, tr, br, bl }.
function perimeter(rect, radii) {
    const x = rect.x, y = rect.y, w = rect.width, h = rect.height;
    const r = { tl: Math.max(0, radii.tl || 0), tr: Math.max(0, radii.tr || 0), br: Math.max(0, radii.br || 0), bl: Math.max(0, radii.bl || 0) };
    const line = (x0, y0, x1, y1, nx, ny) => ({ arc: false, x0: x0, y0: y0, x1: x1, y1: y1, nx: nx, ny: ny, len: Math.hypot(x1 - x0, y1 - y0) });
    const arc = (cx, cy, rad, a0) => ({ arc: true, cx: cx, cy: cy, r: rad, a0: a0, len: rad * Math.PI / 2 });
    return [
        line(x + r.tl, y, x + w - r.tr, y, 0, 1),
        arc(x + w - r.tr, y + r.tr, r.tr, -Math.PI / 2),
        line(x + w, y + r.tr, x + w, y + h - r.br, -1, 0),
        arc(x + w - r.br, y + h - r.br, r.br, 0),
        line(x + w - r.br, y + h, x + r.bl, y + h, 0, -1),
        arc(x + r.bl, y + h - r.bl, r.bl, Math.PI / 2),
        line(x, y + h - r.bl, x, y + r.tl, 1, 0),
        arc(x + r.tl, y + r.tl, r.tl, Math.PI)
    ];
}

// Point and inward normal at distance `u` along one perimeter segment.
function segmentPoint(seg, u) {
    if (!seg.arc) {
        const t = seg.len > 0 ? u / seg.len : 0;
        return { x: seg.x0 + (seg.x1 - seg.x0) * t, y: seg.y0 + (seg.y1 - seg.y0) * t, nx: seg.nx, ny: seg.ny };
    }
    const a = seg.a0 + (seg.r > 0 ? u / seg.r : 0);
    const c = Math.cos(a), s = Math.sin(a);
    return { x: seg.cx + seg.r * c, y: seg.cy + seg.r * s, nx: -c, ny: -s };
}

function perimeterLength(segs) {
    return segs.reduce((sum, seg) => sum + seg.len, 0);
}

// The position along the perimeter nearest to a point (the pointer on a bar).
function nearestOnPerimeter(segs, px, py) {
    let best = Infinity, bestS = 0, start = 0;
    for (const seg of segs) {
        let u;
        if (!seg.arc) {
            const dx = seg.x1 - seg.x0, dy = seg.y1 - seg.y0;
            u = seg.len > 0 ? Math.min(Math.max(((px - seg.x0) * dx + (py - seg.y0) * dy) / seg.len, 0), seg.len) : 0;
        } else {
            let a = Math.atan2(py - seg.cy, px - seg.cx) - seg.a0;
            a = ((a % (2 * Math.PI)) + 2 * Math.PI) % (2 * Math.PI);
            u = seg.r * (a > Math.PI * 1.25 ? 0 : Math.min(a, Math.PI / 2));
        }
        const p = segmentPoint(seg, u);
        const d = Math.hypot(p.x - px, p.y - py);
        if (d < best) {
            best = d;
            bestS = start + u;
        }
        start += seg.len;
    }
    return bestS;
}

// The hole's border as points [{ x, y }], with one swelling of `amplitude`
// px into the desktop centred at `center` (any distance along the perimeter;
// it wraps around) and `half` px each side, a smooth cosine bell. Corners
// are drawn as arcs, and the swelling bends around them.
function holePoints(segs, center, half, amplitude) {
    const total = perimeterLength(segs);
    const samples = [];
    let start = 0;
    for (const seg of segs) {
        if (seg.len > 0 || !seg.arc) {
            const n = seg.arc ? Math.max(2, Math.ceil(seg.len / 6)) : 1;
            for (let k = 0; k < n; k++)
                samples.push(start + seg.len * k / n);
        }
        start += seg.len;
    }
    const bulging = amplitude > 0 && half > 0 && total > 0;
    const c = bulging ? ((center % total) + total) % total : 0;
    if (bulging) {
        for (let k = -24; k <= 24; k++)
            samples.push((((c + half * k / 24) % total) + total) % total);
    }
    samples.sort((a, b) => a - b);
    const points = [];
    let i = 0, segStart = 0;
    for (const sAt of samples) {
        while (i < segs.length - 1 && sAt >= segStart + segs[i].len) {
            segStart += segs[i].len;
            i++;
        }
        const p = segmentPoint(segs[i], Math.min(sAt - segStart, segs[i].len));
        let lift = 0;
        if (bulging) {
            let ds = Math.abs(sAt - c);
            ds = Math.min(ds, total - ds);
            if (ds < half)
                lift = amplitude * (1 + Math.cos(Math.PI * ds / half)) / 2;
        }
        points.push({ x: p.x + p.nx * lift, y: p.y + p.ny * lift });
    }
    return points;
}

// The point on the perimeter at distance `s` (any value; it wraps around).
function pointOnPerimeter(segs, s) {
    const total = perimeterLength(segs);
    if (!(total > 0))
        return { x: 0, y: 0 };
    let rest = ((s % total) + total) % total;
    for (const seg of segs) {
        if (rest <= seg.len)
            return segmentPoint(seg, rest);
        rest -= seg.len;
    }
    return segmentPoint(segs[segs.length - 1], segs[segs.length - 1].len);
}

// How much of the swelling centred at point `p` reaches one bar's lens, 0 to
// 1: full on its own edge, fading over `half` px away from it (so a swelling
// in a corner reaches both bars). rect is the desktop hole.
function lensWeight(edge, p, rect, half) {
    if (!(half > 0))
        return 0;
    const lineDistance = edge === "top" ? Math.abs(p.y - rect.y)
        : edge === "bottom" ? Math.abs(p.y - rect.y - rect.height)
        : edge === "left" ? Math.abs(p.x - rect.x) : Math.abs(p.x - rect.x - rect.width);
    return Math.max(0, 1 - lineDistance / half);
}

