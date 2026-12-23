.pragma library

// The audio wave of the bottom bar (P5-011): where it runs and how high it
// rises, as a lift of the desktop hole's bottom border (barLogic.holePoints).

// Bars style: width and gap of each bar in px (wave.frag).
const BAR_WIDTH = 5;
const BAR_GAP = 3;

// Share of the bottom bar's thickness it goes down while the sound runs:
// the setting `visualizer.lower` in percent (0-90, default 60).
const DIP = 0.6;

function dipShare(percent) {
    const n = Number(percent);
    return Number.isFinite(n) ? Math.max(0, Math.min(90, n)) / 100 : DIP;
}

// Wave style: length in px of one crest and trough.
const WAVELENGTH = 150;

// The hole's outline with its bottom border lowered by `depth` inside each
// region, so the bar can shrink below its border where the wave goes down
// (wave.frag fills it back up to the line). Points on the bottom border (y)
// inside a region move down; where the border crosses a region's end, a
// step is added. Other points stay as they are.
function dip(points, y, regs, depth) {
    const pts = Array.isArray(points) ? points : [];
    const rs = Array.isArray(regs) ? regs.filter(r => r.b > r.a) : [];
    if (!(depth > 0) || rs.length === 0 || pts.length < 2)
        return pts;
    const on = p => Math.abs(p.y - y) < 0.01;
    const inside = x => rs.some(r => x > r.a && x < r.b);
    const out = [];
    for (let i = 0; i < pts.length; i++) {
        const p = pts[i], q = pts[(i + 1) % pts.length];
        out.push(on(p) && inside(p.x) ? { x: p.x, y: y + depth } : { x: p.x, y: p.y });
        if (i === pts.length - 1 || !on(p) || !on(q) || p.x === q.x)
            continue;
        const lo = Math.min(p.x, q.x), hi = Math.max(p.x, q.x);
        const cuts = [];
        for (const r of rs) {
            for (const x of [r.a, r.b]) {
                if (x > lo && x < hi)
                    cuts.push(x);
            }
        }
        cuts.sort((m, n) => q.x > p.x ? m - n : n - m);
        for (const x of cuts) {
            const before = inside(x - (q.x > p.x ? 0.5 : -0.5)), after = inside(x + (q.x > p.x ? 0.5 : -0.5));
            out.push({ x: x, y: before ? y + depth : y }, { x: x, y: after ? y + depth : y });
        }
    }
    return out;
}

// Phase 0..1 of the wave's crests in a region at `clock` (cava frames, with
// a fraction between them): they move away from the player at the speed the
// loudness history crosses the region, `count` values over its length.
function phase(clock, a, b, count, wavelength) {
    const len = Number(b) - Number(a);
    const n = Math.max(2, Number(count) || 2);
    const w = Math.max(1, Number(wavelength) || WAVELENGTH);
    if (!(len > 0) || !Number.isFinite(clock))
        return 0;
    const p = (clock * len / (n - 1) / w) % 1;
    return p < 0 ? p + 1 : p;
}

// Where the wave may run, given the other widgets on the bottom bar
// (`taken`: [{ a, b }] in x, the media widget left out): up to the nearest
// widget on each side of the player, so it never runs behind one. Without a
// player, a widget on the bar's middle takes the player's place.
// Returns { left, right, gapLeft, gapRight } for regions().
function bounds(innerLeft, innerRight, mediaLeft, mediaRight, taken) {
    const spans = (Array.isArray(taken) ? taken : []).filter(t => Number.isFinite(t?.a) && Number.isFinite(t?.b) && t.b > t.a);
    let left = Number(innerLeft), right = Number(innerRight);
    let gl = Number(mediaLeft), gr = Number(mediaRight);
    if (!Number.isFinite(gl) || !Number.isFinite(gr) || gr < gl) {
        const mid = (left + right) / 2;
        const middle = spans.find(t => t.a <= mid && t.b >= mid);
        gl = gr = mid;
        if (middle) {
            gl = middle.a;
            gr = middle.b;
        }
    }
    for (const t of spans) {
        if (t.b <= gl)
            left = Math.max(left, t.b);
        else if (t.a >= gr)
            right = Math.min(right, t.a);
    }
    return { left: left, right: right, gapLeft: gl, gapRight: gr };
}

// What a panel open on the left or right bar takes of the bottom border
// (`rects`: its parts, { x, y, width, height }), as a span for bounds(): from
// that bar to the panel's far side plus `flare`, the curve that joins it to
// the bottom bar. null when no part comes down to where the wave rises
// (`rise` px above the border at `bottom`) or the panel is on another bar.
// It never goes past the player (`gapLeft`, `gapRight`; NaN without one).
function sideSpan(rects, edge, innerLeft, innerRight, bottom, rise, flare, gapLeft, gapRight) {
    const low = (Array.isArray(rects) ? rects : []).filter(r => r?.width > 0 && r?.height > 0 && r.y + r.height > bottom - rise);
    if (low.length === 0 || (edge !== "left" && edge !== "right"))
        return null;
    const mid = (innerLeft + innerRight) / 2;
    if (edge === "left") {
        const far = Math.max(...low.map(r => r.x + r.width)) + flare;
        return { a: innerLeft, b: Math.min(far, Number.isFinite(gapLeft) ? gapLeft : mid) };
    }
    const far = Math.min(...low.map(r => r.x)) - flare;
    return { a: Math.max(far, Number.isFinite(gapRight) ? gapRight : mid), b: innerRight };
}

// Regions along the bottom border, in x, beside the media widget (or the
// middle of the bar without one): [{ a, b, toward }] where `toward` is the
// end next to the player ("a" or "b"), where the lowest frequencies go.
// sides: "both", "left" or "right"; margin: space kept at the bar's ends and
// next to the player.
function regions(innerLeft, innerRight, mediaLeft, mediaRight, sides, margin) {
    const left = Number(innerLeft), right = Number(innerRight);
    if (!(right > left))
        return [];
    let ml = Number(mediaLeft), mr = Number(mediaRight);
    if (!Number.isFinite(ml) || !Number.isFinite(mr) || mr < ml) {
        ml = mr = (left + right) / 2;
    }
    const m = Math.max(0, Number(margin) || 0);
    const out = [];
    if (sides !== "right" && ml - m - (left + m) > 20)
        out.push({ a: left + m, b: ml - m, toward: "b" });
    if (sides !== "left" && right - m - (mr + m) > 20)
        out.push({ a: mr + m, b: right - m, toward: "a" });
    return out;
}

// The frame (the lowered border) and the wave are two surfaces, shown up to
// a couple of frames apart. While the regions move, the desktop would show
// through between them as a bright line, so for LAG frames they overlap: from
// the last regions (`recent`, any order), { wave, cut }, the wave drawn over
// all of them and the border lowered only where all of them agree.
const LAG = 3;

function overlapped(recent) {
    const lists = Array.isArray(recent) ? recent : [];
    const out = { wave: [], cut: [] };
    for (const toward of ["b", "a"]) {
        const found = lists.map(l => (l ?? []).find(r => r.toward === toward)).filter(r => r !== undefined);
        if (found.length === 0)
            continue;
        out.wave.push({ a: Math.min(...found.map(r => r.a)), b: Math.max(...found.map(r => r.b)), toward: toward });
        const a = Math.max(...found.map(r => r.a)), b = Math.min(...found.map(r => r.b));
        if (found.length === lists.length && b > a)
            out.cut.push({ a: a, b: b, toward: toward });
    }
    return out;
}

// Smooth value at position u (0..1) along the bars (Catmull-Rom, never
// below 0).
function sample(values, u) {
    const n = Array.isArray(values) ? values.length : 0;
    if (n === 0)
        return 0;
    if (n === 1)
        return values[0];
    const f = Math.max(0, Math.min(1, u)) * (n - 1);
    const i = Math.min(n - 2, Math.floor(f));
    const t = f - i;
    const p0 = values[Math.max(0, i - 1)], p1 = values[i], p2 = values[i + 1], p3 = values[Math.min(n - 1, i + 2)];
    const v = 0.5 * (2 * p1 + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t * t * t);
    return Math.max(0, v);
}

// How far the border rises at x: the bars spread over each region (lowest
// next to the player), faded to nothing at both ends so the wave leaves the
// straight border smoothly.
function liftAt(x, regs, values, height) {
    for (const r of regs ?? []) {
        if (x < r.a || x > r.b)
            continue;
        const t = (x - r.a) / (r.b - r.a);
        const u = r.toward === "b" ? 1 - t : t;
        const fade = Math.sin(Math.PI * t);
        return Math.max(0, height) * sample(values, u) * fade;
    }
    return 0;
}

// x positions to sample in the regions, every `step` px.
function samplesX(regs, step) {
    const out = [];
    const s = Math.max(1, Number(step) || 4);
    for (const r of regs ?? []) {
        for (let x = r.a; x <= r.b; x += s)
            out.push(x);
        out.push(r.b);
    }
    return out;
}
