.pragma library

// ActionButton state logic. Pure, so it can be unit tested.

// The visual state, in priority order: disabled, pressed, hovered, idle.
// "busy" takes precedence over everything but disabled.
function visualState(enabled, busy, pressed, hovered) {
    if (!enabled)
        return "disabled";
    if (busy)
        return "busy";
    if (pressed)
        return "pressed";
    if (hovered)
        return "hovered";
    return "idle";
}

// True when the key activates a focused button (Enter, Return or Space).
// The key codes come from the caller (Qt.Key_*), so this stays QML-free.
function isActivationKey(key, keys) {
    return key === keys.enter || key === keys.ret || key === keys.space;
}

// Whether a press may emit `clicked`.
function canActivate(enabled, busy) {
    return enabled && !busy;
}
