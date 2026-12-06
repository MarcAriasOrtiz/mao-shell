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
//
// `tab` (optional, P5-004): an open panel drawn as part of the same border,
// { edge, from, to, depth, farRadius, baseRadius } (see tabOutline); the
// border points it covers are replaced by its outline.
function holePoints(segs, center, half, amplitude, tab) {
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
    const outline = tabOutline(segs, tab);
    const points = [];
    let i = 0, segStart = 0, tabDone = outline === null;
    // A tab that wraps past the start is drawn first.
    const wraps = outline !== null && outline.from > outline.to;
    if (wraps) {
        points.push(...outline.points);
        tabDone = true;
    }
    for (const sAt of samples) {
        if (wraps && (sAt <= outline.to || sAt >= outline.from))
            continue;
        if (!tabDone && sAt >= outline.from) {
            if (sAt <= outline.to)
                continue;
            points.push(...outline.points);
            tabDone = true;
        }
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
    if (!tabDone)
        points.push(...outline.points);
    return points;
}

const TAB_SEGMENT = { top: 0, right: 2, bottom: 4, left: 6 };

// An open panel as part of the hole's border (P5-004): a tab that grows out
// of the edge of `tab.edge` ("top", "right", "bottom" or "left"), covering
// `from` to `to` px along that edge's straight segment (in the perimeter's
// direction, clockwise), `depth` px deep, with rounded far corners
// (`farRadius`) and concave fillets joining the bar (`baseRadius`). Radii
// shrink to fit, so a shallow tab is a soft bump, like the hover swelling it
// grows from. `snapStart` / `snapEnd`: that side reaches the neighbouring bar
// instead (the panel fills the corner and joins that bar with a fillet).
// Returns { from, to, points }: the perimeter distances it covers (from > to
// when it wraps past the start) and its outline in order, or null.
function tabOutline(segs, tab) {
    const index = TAB_SEGMENT[tab?.edge];
    const seg = index === undefined ? null : segs[index];
    if (seg === null || seg === undefined || seg.arc || !(tab.depth > 0) || !(seg.len > 0))
        return null;
    const prevArc = segs[(index + 7) % 8], nextArc = segs[(index + 1) % 8];
    const prevSeg = segs[(index + 6) % 8], nextSeg = segs[(index + 2) % 8];
    const d = tab.depth;
    // Snapping needs the tab to reach past the corner's curve.
    const snapStart = tab.snapStart === true && d > prevArc.r;
    const snapEnd = tab.snapEnd === true && d > nextArc.r;
    const a = snapStart ? -prevArc.r : Math.max(0, Math.min(tab.from, tab.to));
    const b = snapEnd ? seg.len + nextArc.r : Math.min(seg.len, Math.max(tab.from, tab.to));
    if (!(b > a))
        return null;
    const farR = Math.max(0, Math.min(tab.farRadius || 0, d / 2, (b - a) / 2));
    const base = Math.max(0, Math.min(tab.baseRadius || 0, d / 2));
    const baseA = snapStart ? Math.max(0, Math.min(base, prevSeg.len - (d - prevArc.r))) : Math.min(base, a);
    const baseB = snapEnd ? Math.max(0, Math.min(base, nextSeg.len - (d - nextArc.r))) : Math.min(base, seg.len - b);
    const dx = (seg.x1 - seg.x0) / seg.len, dy = (seg.y1 - seg.y0) / seg.len;
    const at = (u, depth) => ({ x: seg.x0 + dx * u + seg.nx * depth, y: seg.y0 + dy * u + seg.ny * depth });
    const steps = 8;
    const quarter = f => {
        for (let k = 0; k <= steps; k++)
            f(Math.PI / 2 * k / steps);
    };
    const points = [];
    if (snapStart) {
        // Down the previous bar, then a fillet into the far side.
        quarter(th => points.push(at(a + baseA - baseA * Math.cos(th), d + baseA - baseA * Math.sin(th))));
    } else {
        quarter(th => points.push(at(a - baseA + baseA * Math.sin(th), baseA - baseA * Math.cos(th))));
        quarter(ph => points.push(at(a + farR - farR * Math.cos(ph), d - farR + farR * Math.sin(ph))));
    }
    if (snapEnd) {
        quarter(th => points.push(at(b - baseB + baseB * Math.sin(th), d + baseB - baseB * Math.cos(th))));
    } else {
        quarter(ph => points.push(at(b - farR + farR * Math.sin(ph), d - farR + farR * Math.cos(ph))));
        quarter(th => points.push(at(b + baseB - baseB * Math.cos(th), baseB - baseB * Math.sin(th))));
    }
    const total = perimeterLength(segs);
    let start = 0;
    for (let k = 0; k < index; k++)
        start += segs[k].len;
    const prevStart = (start - prevArc.len - prevSeg.len + total) % total;
    const nextStart = start + seg.len + nextArc.len;
    const from = snapStart ? prevStart + prevSeg.len - (d - prevArc.r + baseA) : start + a - baseA;
    const to = snapEnd ? (nextStart + (d - nextArc.r) + baseB) % total : start + b + baseB;
    return { from: from, to: to, points: points };
}

// How close (px) a panel may come to a neighbouring bar before it joins it.
const PANEL_SNAP = 64;

// A widget panel's rectangle while it opens (P5-004), in frame coordinates
// { x, y, width, height, snapLow, snapHigh }. It grows out of the hover
// swelling at the widget (`startAlong` by `startDepth` px at `openness` 0) to
// its full size (`fullAlong` by `fullDepth`) at 1; openness may pass 1 a
// little (elastic). Placed centred on the widget (`center`, px along the
// bar) and kept `margin` px from the ends of the desktop area `inner`; a side
// closer than `snap` px to the neighbouring bar reaches it (snapLow: toward
// smaller coordinates).
function panelGeometry(g) {
    const vertical = g.edge === "left" || g.edge === "right";
    const lo = vertical ? g.inner.y : g.inner.x;
    const hi = lo + (vertical ? g.inner.height : g.inner.width);
    let fullLo = place(g.center, g.fullAlong, lo + g.margin, hi - g.margin);
    let fullHi = fullLo + g.fullAlong;
    const snapLow = fullLo - lo < g.snap;
    const snapHigh = hi - fullHi < g.snap;
    if (snapLow)
        fullLo = lo;
    if (snapHigh)
        fullHi = hi;
    const o = Math.max(0, g.openness);
    const c = Math.min(Math.max(g.center, fullLo), fullHi);
    const s0 = Math.min(g.startAlong, fullHi - fullLo);
    const a = Math.max(lo, c - s0 / 2 + (fullLo - (c - s0 / 2)) * o);
    const b = Math.min(hi, c + s0 / 2 + (fullHi - (c + s0 / 2)) * o);
    const depth = Math.max(0, g.startDepth + (g.fullDepth - g.startDepth) * o);
    const along = Math.max(0, b - a);
    const base = g.edge === "top" ? g.inner.y : g.edge === "bottom" ? g.inner.y + g.inner.height - depth
        : g.edge === "left" ? g.inner.x : g.inner.x + g.inner.width - depth;
    return vertical ? { x: base, y: a, width: depth, height: along, snapLow: snapLow, snapHigh: snapHigh }
        : { x: a, y: base, width: along, height: depth, snapLow: snapLow, snapHigh: snapHigh };
}

// The tab (for holePoints) of a panel rectangle on `edge`: its range along
// that edge's segment of the perimeter `segs`, its depth and which sides join
// the neighbouring bars (the perimeter runs clockwise, so "low" is its start
// on the top and right bars and its end on the bottom and left ones). null
// without a rectangle.
function panelTab(segs, edge, rect, snapLow, snapHigh, farRadius, baseRadius) {
    const seg = segs?.[TAB_SEGMENT[edge]];
    if (!seg || !(rect?.width > 0) || !(rect?.height > 0) || !(seg.len > 0))
        return null;
    const dx = (seg.x1 - seg.x0) / seg.len, dy = (seg.y1 - seg.y0) / seg.len;
    const u1 = (rect.x - seg.x0) * dx + (rect.y - seg.y0) * dy;
    const u2 = (rect.x + rect.width - seg.x0) * dx + (rect.y + rect.height - seg.y0) * dy;
    const forward = dx + dy > 0;
    const vertical = edge === "left" || edge === "right";
    return {
        edge: edge,
        from: Math.min(u1, u2),
        to: Math.max(u1, u2),
        depth: vertical ? rect.width : rect.height,
        farRadius: farRadius,
        baseRadius: baseRadius,
        snapStart: forward ? snapLow : snapHigh,
        snapEnd: forward ? snapHigh : snapLow
    };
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

