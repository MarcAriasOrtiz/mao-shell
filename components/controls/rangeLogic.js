.pragma library

// Value logic shared by Slider and Dial. Values are 0..1. Pure.

// The dial's arc: 270 degrees, open at the bottom. Angles are in degrees,
// clockwise, 0 at three o'clock (as PathAngleArc draws them).
const DIAL_START = 135;
const DIAL_SWEEP = 270;

function clamp(value) {
    const n = Number(value);
    return Number.isFinite(n) ? Math.max(0, Math.min(1, n)) : 0;
}

// Rounds to whole steps, avoiding 0.30000000000000004.
function snap(value, step) {
    const v = clamp(value);
    return step > 0 ? clamp(Math.round(Math.round(v / step) * step * 1e6) / 1e6) : v;
}

// Value of a pointer position along a track.
function fromPosition(position, length) {
    return length > 0 ? clamp(position / length) : 0;
}

// Value of a pointer at (dx, dy) from the dial's centre. A pointer in the open
// part at the bottom takes the nearest end. `previous` keeps a drag from
// jumping between both ends across that gap.
function fromAngle(dx, dy, previous) {
    if (dx === 0 && dy === 0)
        return clamp(previous);
    let angle = Math.atan2(dy, dx) * 180 / Math.PI - DIAL_START;
    angle = ((angle % 360) + 360) % 360;
    if (angle > DIAL_SWEEP)
        angle = angle - DIAL_SWEEP < (360 - DIAL_SWEEP) / 2 ? DIAL_SWEEP : 0;
    const value = clamp(angle / DIAL_SWEEP);
    if (previous >= 0 && Math.abs(value - previous) > 0.5)
        return previous > 0.5 ? 1 : 0;
    return value;
}

// The value a key asks for, or -1 when the key does nothing here.
// keys: { up: [...], down: [...], pageUp, pageDown, home, end }.
function fromKey(key, keys, value, step) {
    if (keys.up.includes(key))
        return snap(value + step, step);
    if (keys.down.includes(key))
        return snap(value - step, step);
    if (key === keys.pageUp)
        return snap(value + 4 * step, step);
    if (key === keys.pageDown)
        return snap(value - 4 * step, step);
    if (key === keys.home)
        return 0;
    if (key === keys.end)
        return 1;
    return -1;
}

function percent(value) {
    return `${Math.round(clamp(value) * 100)} %`;
}
