.pragma library

// The audio wave of the bottom bar (P5-011): where it runs and how high it
// rises, as a lift of the desktop hole's bottom border (barLogic.holePoints).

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
