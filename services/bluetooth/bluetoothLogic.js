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

// The devices worth showing: paired or connected ones (discovered strangers
// are left out until the Phase 4 pairing flow), connected first, then by
// name, then by address.
function visibleDevices(devices) {
    const list = Array.isArray(devices) ? devices : [];
    return list.filter(d => d && (d.paired || d.connected || d.state === "connecting"))
        .sort((a, b) => Number(b.connected) - Number(a.connected)
            || String(a.name).localeCompare(String(b.name))
            || String(a.address).localeCompare(String(b.address)));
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
    return `unknown action "${action}"`;
}

// Status: "initializing" until BlueZ reports an adapter or the grace period
// ends, then "ready" with an adapter, else "unavailable".
function status(hasAdapter, graceOver) {
    if (hasAdapter)
        return "ready";
    return graceOver ? "unavailable" : "initializing";
}
