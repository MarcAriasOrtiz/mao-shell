.pragma library

// Icons and texts of the network widget. Pure. Inputs are NetworkService's
// primary, wifi and connectivity values.

function icon(primary, wifi) {
    if (!primary)
        return wifi ? "wifi-off" : "network-off";
    return primary.type === "wifi" ? "wifi" : "ethernet";
}

// Translation key of the connection state. Connectivity that NetworkManager
// does not check ("unknown") says nothing against a connection.
function stateKey(status, primary, connectivity) {
    if (status !== "ready")
        return "network.unavailable";
    if (!primary)
        return "network.disconnected";
    if (connectivity === "portal")
        return "network.portal";
    if (connectivity === "limited" || connectivity === "none")
        return "network.limited";
    return "network.connected";
}

function hasProblem(primary, connectivity) {
    return !!primary && ["portal", "limited", "none"].includes(connectivity);
}

// Bytes per second as "12 kB/s" or "1.4 MB/s", in the locale.
function rate(bytes, locale) {
    if (typeof bytes !== "number" || !isFinite(bytes))
        return "";
    const units = ["B/s", "kB/s", "MB/s", "GB/s"];
    let value = bytes;
    let i = 0;
    while (value >= 999.5 && i < units.length - 1) {
        value /= 1000;
        i++;
    }
    return `${Number(value).toLocaleString(locale, "f", i >= 2 ? 1 : 0)} ${units[i]}`;
}

// Link speed in Mb/s as text.
function linkSpeed(mbps) {
    if (!(mbps > 0))
        return "";
    return mbps >= 1000 ? `${mbps / 1000} Gb/s` : `${mbps} Mb/s`;
}
