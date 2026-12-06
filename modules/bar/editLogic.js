.pragma library

// Drag-and-drop geometry of Desktop Edit Mode (P4-020). Pure, so it can be
// unit tested. Positions are along a bar: x on the top and bottom bars, y on
// the left and right ones.

const SECTIONS = ["start", "center", "end"];
// How far inside the desktop area a drop still counts for a bar, in bar
// thicknesses.
const REACH = 1.5;
// Pointer travel (px) before a press becomes a drag.
const DRAG_THRESHOLD = 8;

// The bar under a point: bars is [{ edge, x, y, width, height }] (the bar
// areas), each one reaching `reach` times its thickness into the desktop
// area. The first match wins; "" when none.
function barAt(bars, x, y, reach) {
    for (const b of bars ?? []) {
        const vertical = b.edge === "left" || b.edge === "right";
        const extra = (vertical ? b.width : b.height) * (reach - 1);
        const left = b.edge === "right" ? b.x - extra : b.x;
        const right = b.edge === "left" ? b.x + b.width + extra : b.x + b.width;
        const top = b.edge === "bottom" ? b.y - extra : b.y;
        const bottom = b.edge === "top" ? b.y + b.height + extra : b.y + b.height;
        if (x >= left && x < right && y >= top && y < bottom)
            return b.edge;
    }
    return "";
}

// The section at position `t` of a bar of `length`: its first, middle or
// last third.
function sectionAt(t, length) {
    if (!(length > 0))
        return "start";
    const third = Math.min(2, Math.max(0, Math.floor(t / (length / 3))));
    return SECTIONS[third];
}

// Where a drop at `t` goes in a section: hosts is [{ id, start, size }], the
// section's shown widgets in order (without the dragged one). Returns
// { before, at }: the id of the widget it goes before ("" for the end) and
// the position of that gap, for the drop marker. An empty section's gap is
// at `empty`.
function dropPoint(hosts, t, empty) {
    const list = (hosts ?? []).filter(h => h.size > 0);
    for (let i = 0; i < list.length; i++) {
        if (t < list[i].start + list[i].size / 2) {
            const prev = list[i - 1];
            return { before: list[i].id, at: prev ? (prev.start + prev.size + list[i].start) / 2 : list[i].start };
        }
    }
    const last = list[list.length - 1];
    return { before: "", at: last ? last.start + last.size : empty };
}

// The key's action in edit mode, or "": { action, arg }. Keys are Qt key
// codes passed in by the caller, so this file does not depend on QtQuick.
// keys: { tab, backtab, left, right, up, down, del, backspace, enter, ret,
// plus, minus, equal, h, a, v, z, escape }; ctrl: Control held.
function keyAction(key, ctrl, shift, keys) {
    if (key === keys.escape)
        return { action: "done", arg: null };
    if (key === keys.backtab || (key === keys.tab && shift))
        return { action: "select", arg: -1 };
    if (key === keys.tab)
        return { action: "select", arg: 1 };
    const sides = { [keys.left]: "left", [keys.right]: "right", [keys.up]: "top", [keys.down]: "bottom" };
    if (sides[key] !== undefined)
        return ctrl ? { action: "bar", arg: sides[key] } : { action: "move", arg: key === keys.left || key === keys.up ? -1 : 1 };
    if (key === keys.z && ctrl)
        return { action: "undo", arg: null };
    if (key === keys.del || key === keys.backspace)
        return { action: "remove", arg: null };
    if (key === keys.enter || key === keys.ret)
        return { action: "settings", arg: null };
    if (key === keys.plus || key === keys.equal)
        return { action: "resize", arg: 1 };
    if (key === keys.minus)
        return { action: "resize", arg: -1 };
    if (key === keys.h)
        return { action: "hide", arg: null };
    if (key === keys.a)
        return { action: "add", arg: null };
    if (key === keys.v)
        return { action: "visibility", arg: null };
    return { action: "", arg: null };
}

// The next visibility mode, for the V key.
function nextVisibility(mode) {
    const modes = ["always", "autohide", "hidden"];
    return modes[(modes.indexOf(mode) + 1) % modes.length];
}
