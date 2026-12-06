.pragma library

// Layout of the workspaces widget's sliding indicator (P5-005 user request,
// 2026-12-06). Pure.

// The span { lo, hi } of segment `index` along the widget, given every
// segment's final length (not its animated one) and the spacing; null when
// the index is out of range.
function span(lengths, spacing, index) {
    const list = Array.isArray(lengths) ? lengths : [];
    if (!Number.isInteger(index) || index < 0 || index >= list.length)
        return null;
    let lo = 0;
    for (let i = 0; i < index; i++)
        lo += Math.max(0, list[i] || 0) + spacing;
    return { lo: lo, hi: lo + Math.max(0, list[index] || 0) };
}

// Durations of the indicator's two ends when it moves from `from` to `to`
// spans: the leading end (toward the move) arrives first and the trailing
// one later, so it stretches and catches up like a drop. { lo, hi } in ms.
function durations(from, to, duration) {
    const d = Math.max(0, duration || 0);
    if (from === null || to === null || from === undefined || to === undefined || to.lo === from.lo)
        return { lo: d, hi: d };
    const lead = Math.round(d * 0.6);
    return to.lo > from.lo ? { lo: d, hi: lead } : { lo: lead, hi: d };
}
