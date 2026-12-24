.pragma library

// Mouse wheel over bar widgets (P5-003). Pure.
//
// One notch is 120 in Qt's angleDelta; a touchpad sends smaller deltas, kept
// until they add up to a notch.
const NOTCH = 120;

// Returns { steps, rest }: whole notches (positive away from the user, "up")
// and what is left for the next event.
function notches(rest, delta) {
    const total = (Number.isFinite(rest) ? rest : 0) + (Number.isFinite(delta) ? delta : 0);
    const steps = Math.trunc(total / NOTCH);
    return { steps: steps, rest: total - steps * NOTCH };
}

// The delta of a wheel event along one axis: the larger of the two, so a
// horizontal swipe also works.
function delta(x, y) {
    return Math.abs(x) > Math.abs(y) ? -x : y;
}
