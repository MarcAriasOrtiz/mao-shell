.pragma library

// Whether keyboard focus is shown after the focused item changed at `now`
// (ms), the last pointer press or release being at `pointerAt`. A move
// within `graceMs` of the pointer still comes from it, so the current state
// (`shown`) stays; a later one comes from the keyboard.
function shownAfterFocusMove(now, pointerAt, graceMs, shown) {
    if (!Number.isFinite(now) || !Number.isFinite(pointerAt))
        return true;
    return now - pointerAt > Math.max(0, graceMs) ? true : shown === true;
}
