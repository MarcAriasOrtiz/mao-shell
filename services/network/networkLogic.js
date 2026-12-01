.pragma library

// Pure helpers for NetworkService (COMPONENT_SPECS.md §14). Devices are passed
// as plain objects, so everything here can be unit tested without D-Bus.

// Quickshell.Networking enums, by value.
const CONNECTIVITY = ["unknown", "none", "portal", "limited", "full"];   // NetworkConnectivity
const STATES = ["unknown", "connecting", "connected", "disconnecting", "disconnected"];  // ConnectionState
const TYPES = ["none", "wifi", "wired"];                                // DeviceType

// Primary connection preference: wired before Wi-Fi.
const PREFERENCE = ["wired", "wifi"];

function connectivityName(value) {
    return CONNECTIVITY[value] ?? "unknown";
}

function stateName(value) {
    return STATES[value] ?? "unknown";
}

function typeName(value) {
    return TYPES[value] ?? "none";
}

// Wi-Fi signal (0..1 from Quickshell) as a whole percentage, or null.
function signalPercent(value) {
    const n = Number(value);
    if (value === null || value === undefined || !Number.isFinite(n))
        return null;
    return Math.round(Math.min(1, Math.max(0, n)) * 100);
}

// The name shown for a wired connection: the profile name when the device
// has exactly one profile (Quickshell does not say which of several is
// active), else the interface name.
function wiredName(device, profiles) {
    const list = Array.isArray(profiles) ? profiles.filter(p => typeof p === "string" && p !== "") : [];
    return list.length === 1 ? list[0] : String(device ?? "");
}

// The primary connection among plain devices
//   { name, type ("wired"|"wifi"), connected, network: { name, signal } | null,
//     linkSpeed }:
// the first connected device by type preference (wired, then Wi-Fi), then by
// interface name; null when nothing is connected.
// Result: { type, device, name, signal (percent or null), linkSpeed (Mb/s or null) }.
function selectPrimary(devices) {
    const list = Array.isArray(devices) ? devices : [];
    const rank = d => {
        const i = PREFERENCE.indexOf(d.type);
        return i < 0 ? PREFERENCE.length : i;
    };
    const connected = list.filter(d => d && d.connected === true && PREFERENCE.includes(d.type))
        .sort((a, b) => rank(a) - rank(b) || String(a.name).localeCompare(String(b.name)));
    if (connected.length === 0)
        return null;
    const d = connected[0];
    return {
        type: d.type,
        device: d.name,
        name: d.network?.name ?? d.name,
        signal: d.type === "wifi" ? (d.network?.signal ?? null) : null,
        linkSpeed: d.type === "wired" && d.linkSpeed > 0 ? d.linkSpeed : null
    };
}

// Status: "ready" with a backend, else "unavailable".
function status(hasBackend) {
    return hasBackend ? "ready" : "unavailable";
}
