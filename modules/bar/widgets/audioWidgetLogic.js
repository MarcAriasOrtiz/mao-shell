.pragma library

// Icons and texts of the audio widget. Pure. A device is AudioService's sink or
// source summary: { volume, muted } (null until known), or null.

function known(device) {
    return !!device && typeof device.volume === "number";
}

function outputIcon(device) {
    if (!known(device) || device.muted)
        return "volume-muted";
    return device.volume < 0.4 ? "volume-low" : "volume";
}

function inputIcon(device) {
    return !known(device) || device.muted ? "mic-muted" : "mic";
}

// The real volume, which other tools may set above 100 %.
function percent(device) {
    return known(device) ? Math.round(device.volume * 100) : 0;
}


// The volume after `steps` wheel notches of `step` percent, on a grid of that
// step. The wheel never raises it above 100 %, but a volume already above
// (set by another tool) can be lowered from where it is. null when unknown.
function wheelVolume(device, steps, step) {
    if (!known(device) || !Number.isFinite(steps) || steps === 0)
        return null;
    const size = Math.max(1, Math.min(20, Math.round(step) || 5));
    const now = Math.round(device.volume * 100);
    const grid = (steps > 0 ? Math.floor(now / size) : Math.ceil(now / size)) * size;
    const target = grid + steps * size;
    return (steps > 0 ? Math.min(target, Math.max(100, now)) : Math.max(0, target)) / 100;
}
