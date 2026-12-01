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

// Interfaces and addresses from `ip -j address show`, or null when the text
// is not the expected JSON: [{ name, state, ipv4: [cidr], ipv6: [cidr] }].
// The loopback interface, link-local and host-scope addresses are left out;
// interfaces without addresses are kept (a link without an IP is useful to
// show). Names and addresses are validated before use.
function parseAddresses(text) {
    let data;
    try {
        data = JSON.parse(String(text ?? ""));
    } catch (e) {
        return null;
    }
    if (!Array.isArray(data))
        return null;
    const result = [];
    for (const link of data) {
        const name = link?.ifname;
        if (typeof name !== "string" || !/^[^\s/]{1,15}$/.test(name) || name === "lo")
            continue;
        const entry = { name: name, state: String(link.operstate ?? "UNKNOWN").toLowerCase(), ipv4: [], ipv6: [] };
        for (const a of Array.isArray(link.addr_info) ? link.addr_info : []) {
            const cidr = address(a);
            if (cidr !== "")
                (a.family === "inet" ? entry.ipv4 : entry.ipv6).push(cidr);
        }
        result.push(entry);
    }
    return result;
}

// "address/prefix" for a global-scope IPv4 or IPv6 entry, else "".
function address(a) {
    if (!a || a.scope !== "global" || !Number.isInteger(a.prefixlen))
        return "";
    const local = String(a.local ?? "");
    if (a.family === "inet" && /^(\d{1,3}\.){3}\d{1,3}$/.test(local) && a.prefixlen >= 0 && a.prefixlen <= 32)
        return `${local}/${a.prefixlen}`;
    if (a.family === "inet6" && /^[0-9a-f:.]{2,45}$/i.test(local) && local.includes(":") && a.prefixlen >= 0 && a.prefixlen <= 128)
        return `${local}/${a.prefixlen}`;
    return "";
}

// The primary connection with its device's first IPv4 and IPv6 address
// (without prefix), or null.
function withAddresses(primary, interfaces) {
    if (!primary)
        return null;
    const iface = (Array.isArray(interfaces) ? interfaces : []).find(i => i.name === primary.device);
    const first = list => list?.length > 0 ? list[0].split("/")[0] : null;
    return Object.assign({}, primary, { ipv4: first(iface?.ipv4), ipv6: first(iface?.ipv6) });
}
