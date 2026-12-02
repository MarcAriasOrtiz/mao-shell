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
// show). VPN interfaces also have `vpn`, their kind (`ip -d` gives it). Names and addresses are validated before use.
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
        const vpn = vpnKind(link.linkinfo);
        if (vpn !== "")
            entry.vpn = vpn;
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

// The kind of a VPN interface from `ip -d` linkinfo, "" for any other. A tap
// device is a virtual machine's or a bridge's, not a VPN.
function vpnKind(info) {
    const kind = info?.info_kind;
    if (kind === "tun")
        return info.info_data?.type === "tun" ? "tun" : "";
    return ["wireguard", "ppp", "xfrm", "vti"].includes(kind) ? kind : "";
}

// VPN interfaces as [{ name, kind, connected, ipv4 }]; connected means it has an
// address.
function vpns(interfaces) {
    return (Array.isArray(interfaces) ? interfaces : []).filter(i => !!i.vpn).map(i => ({
        name: i.name,
        kind: i.vpn,
        connected: i.ipv4.length + i.ipv6.length > 0,
        ipv4: i.ipv4.length > 0 ? i.ipv4[0].split("/")[0] : null
    }));
}

// Byte counters from /proc/net/dev: { name: { rx, tx } }, or null.
function parseCounters(text) {
    const out = {};
    let found = false;
    for (const line of String(text ?? "").split("\n")) {
        const match = /^\s*([^\s:]{1,15}):\s*(.+)$/.exec(line);
        if (!match)
            continue;
        const fields = match[2].trim().split(/\s+/).map(Number);
        if (fields.length < 16 || !fields.every(Number.isFinite))
            continue;
        out[match[1]] = { rx: fields[0], tx: fields[8] };
        found = true;
    }
    return found ? out : null;
}

// Bytes per second per interface between two samples. An interface that is new,
// or whose counters went back, has no rate yet.
function rates(before, after, seconds) {
    const out = {};
    if (!before || !after || !(seconds > 0))
        return out;
    for (const name of Object.keys(after)) {
        const a = before[name];
        const b = after[name];
        if (a && b.rx >= a.rx && b.tx >= a.tx)
            out[name] = { rx: (b.rx - a.rx) / seconds, tx: (b.tx - a.tx) / seconds };
    }
    return out;
}

// Quickshell's WifiSecurityType by value, reduced to what the user must give:
// "open", "password" or "unsupported" (enterprise, WEP, unknown).
function securityName(value) {
    const names = ["unsupported", "password", "unsupported", "password", "unsupported", "password",
        "unsupported", "unsupported", "unsupported", "open", "open", "unsupported"];
    return names[value] ?? "unsupported";
}

// Connected first, then known, then by signal and name. Hidden networks have
// no name and are left out.
function sortNetworks(networks) {
    return networks.filter(n => n.name !== "").sort((a, b) => (b.connected - a.connected) || (b.known - a.known)
        || ((b.signal ?? 0) - (a.signal ?? 0)) || a.name.localeCompare(b.name));
}

// "" when the password can be used with WPA: 8 to 63 printable ASCII
// characters, or 64 hexadecimal digits. Otherwise "invalid".
function passwordProblem(password) {
    const text = String(password ?? "");
    return /^[\x20-\x7e]{8,63}$/.test(text) || /^[0-9a-f]{64}$/i.test(text) ? "" : "invalid";
}

// Reason for a connection failure (ConnectionFailReason by value).
function failure(reason) {
    return ["failed", "password", "failed", "failed", "password", "lost"][reason] ?? "failed";
}

// What became of a request { action, network, value } after `seconds`:
// "" (still waiting), "done", "failed" or "timeout". `net` is the network now, or null.
function outcome(request, net, wifiEnabled, seconds) {
    let done = false;
    if (request.action === "connect")
        done = net?.connected === true;
    else if (request.action === "disconnect")
        done = !net || net.state === "disconnected";
    else if (request.action === "forget")
        done = !net || !net.known;
    else
        done = wifiEnabled === request.value;
    if (done)
        return "done";
    if (request.action === "connect")
        return seconds >= 60 ? "timeout" : seconds >= 10 && (!net || net.state === "disconnected") ? "failed" : "";
    return seconds >= 10 ? "timeout" : "";
}

// The user's names for connections: [{ id, name }], with id "wired:<interface>",
// "wifi:<SSID>" or "vpn:<interface>".
const MAX_ALIASES = 200;

function aliasOf(aliases, id) {
    const hit = (Array.isArray(aliases) ? aliases : []).find(a => a && a.id === id && typeof a.name === "string");
    return hit ? hit.name : "";
}

// The list with one name changed; an empty name, or the original one, removes
// it. Null when the id or the name is not valid.
function withAlias(aliases, id, name, original) {
    const text = String(name ?? "").replace(/\s+/g, " ").trim();
    if (!/^(wired|wifi|vpn):./.test(id) || text.length > 64)
        return null;
    const rest = (Array.isArray(aliases) ? aliases : []).filter(a => a && typeof a.id === "string" && typeof a.name === "string" && a.id !== id);
    return text === "" || text === original ? rest : rest.concat([{ id: id, name: text }]).slice(-MAX_ALIASES);
}

// The alias id of the primary connection, "" without one.
function primaryId(primary) {
    if (!primary)
        return "";
    return primary.type === "wifi" ? `wifi:${primary.name}` : `wired:${primary.device}`;
}
