.pragma library

// Pure helpers for BluetoothService (COMPONENT_SPECS.md §15). Adapters and
// devices are passed as plain objects, so everything here can be unit tested
// without D-Bus.

// Quickshell.Bluetooth enums, by value.
const ADAPTER_STATES = ["disabled", "enabled", "enabling", "disabling", "blocked"];  // BluetoothAdapterState
const DEVICE_STATES = ["disconnected", "connected", "disconnecting", "connecting"];   // BluetoothDeviceState

// BlueZ icon names (freedesktop device icons) to device types.
const TYPES = {
    "audio-headset": "headset",
    "audio-headphones": "headphones",
    "audio-card": "speaker",
    "input-gaming": "gamepad",
    "input-keyboard": "keyboard",
    "input-mouse": "mouse",
    "input-tablet": "tablet",
    "phone": "phone",
    "computer": "computer",
    "camera-video": "camera",
    "camera-photo": "camera",
    "printer": "printer",
    "network-wireless": "network"
};

// Device types by category, in the order they are shown. A type in none of
// them is "other".
const CATEGORIES = [
    { name: "audio", types: ["headset", "headphones", "speaker"] },
    { name: "input", types: ["keyboard", "mouse", "gamepad", "tablet"] },
    { name: "other", types: [] }
];

function category(type) {
    return (CATEGORIES.find(c => c.types.includes(type)) ?? CATEGORIES[CATEGORIES.length - 1]).name;
}

// Keeps the order inside each category.
function byCategory(devices) {
    return CATEGORIES.reduce((all, c) => all.concat(devices.filter(d => d.category === c.name)), []);
}

function adapterStateName(value) {
    return ADAPTER_STATES[value] ?? "disabled";
}

function deviceStateName(value) {
    return DEVICE_STATES[value] ?? "disconnected";
}

function deviceType(icon) {
    return TYPES[String(icon ?? "")] ?? "other";
}

// A Bluetooth address: six pairs of hex digits separated by colons.
function isAddress(text) {
    return typeof text === "string" && /^([0-9A-F]{2}:){5}[0-9A-F]{2}$/i.test(text);
}

// Battery (0..1 from Quickshell) as a whole percentage, or null when the
// device does not report one.
function batteryPercent(available, value) {
    const n = Number(value);
    if (!available || !Number.isFinite(n))
        return null;
    return Math.round(Math.min(1, Math.max(0, n)) * 100);
}

// The user's devices: paired or connected ones, connected first, then by name,
// then by address. Discovered strangers are in nearbyDevices.
function visibleDevices(devices) {
    const list = Array.isArray(devices) ? devices : [];
    return list.filter(d => d && (d.paired || d.connected || d.state === "connecting"))
        .sort((a, b) => Number(b.connected) - Number(a.connected)
            || String(a.name).localeCompare(String(b.name))
            || String(a.address).localeCompare(String(b.address)));
}

// Discovered devices that can be paired. Those without a name (BlueZ gives
// their address as the name) are left out: they cannot be recognized.
function nearbyDevices(devices) {
    const list = Array.isArray(devices) ? devices : [];
    return list.filter(d => d && !d.paired && !d.connected && d.state !== "connecting" && d.name !== ""
            && d.name.replace(/[-_]/g, ":").toUpperCase() !== String(d.address).toUpperCase())
        .sort((a, b) => a.name.localeCompare(b.name) || a.address.localeCompare(b.address));
}

// Why a request cannot be sent, or "" when it can.
//   adapter: { enabled, state } or null; device: { paired, connected, state } or null.
function refusal(action, adapter, device) {
    if (!adapter)
        return "no Bluetooth adapter";
    if (action === "enable" || action === "disable")
        return action === "enable" && adapter.state === "blocked" ? "the adapter is blocked (rfkill)" : "";
    if (!adapter.enabled)
        return "Bluetooth is off";
    if (!device)
        return "no such device";
    if (action === "connect") {
        if (!device.paired)
            return "the device is not paired";
        if (device.connected || device.state === "connecting")
            return "already connected or connecting";
        return "";
    }
    if (action === "disconnect")
        return device.connected ? "" : "not connected";
    if (action === "pair")
        return device.paired ? "already paired" : "";
    if (action === "remove")
        return device.paired ? "" : "the device is not paired";
    return `unknown action "${action}"`;
}

const TIMEOUTS = { connect: 40, disconnect: 15, remove: 10, enable: 10, disable: 10 };

// How a request goes: "" (in progress), "done", or why it failed.
//   request: { action, address, tried }: tried is true once the device was seen
//   connecting. BlueZ's refusal of a connection shows only as its end.
function outcome(request, adapter, device, seconds) {
    const action = request.action;
    if (!adapter)
        return "failed";
    if (action === "enable" || action === "disable") {
        if (adapter.enabled === (action === "enable"))
            return "done";
        if (action === "enable" && adapter.state === "blocked")
            return "blocked";
    } else if (action === "remove") {
        if (!device || !device.paired)
            return "done";
    } else if (!adapter.enabled || !device) {
        return "failed";
    } else if (action === "connect") {
        if (device.connected)
            return "done";
        if (request.tried && device.state === "disconnected")
            return "unreachable";
    } else if (action === "disconnect" && !device.connected) {
        return "done";
    }
    return seconds > (TIMEOUTS[action] ?? 10) ? "timeout" : "";
}

// Status: "initializing" until BlueZ reports an adapter or the grace period
// ends, then "ready" with an adapter, else "unavailable".
function status(hasAdapter, graceOver) {
    if (hasAdapter)
        return "ready";
    return graceOver ? "unavailable" : "initializing";
}
