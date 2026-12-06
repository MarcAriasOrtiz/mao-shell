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
