.pragma library

// Icons, rows and texts of the Bluetooth widget. Pure. Inputs are
// BluetoothService's values.

const DEVICE_ICONS = {
    headset: "headphones", headphones: "headphones", speaker: "speaker",
    keyboard: "keyboard", mouse: "mouse", gamepad: "gamepad", phone: "phone"
};
const KNOWN_TYPES = ["headset", "headphones", "speaker", "keyboard", "mouse", "gamepad", "tablet", "phone", "computer", "camera", "printer", "network"];

function icon(adapter, connectedCount) {
    if (!adapter || !adapter.enabled)
        return "bluetooth-off";
    return connectedCount > 0 ? "bluetooth-connected" : "bluetooth";
}

function deviceIcon(type) {
    return DEVICE_ICONS[type] ?? "device";
}

function typeKey(type) {
    return `bluetooth.type.${KNOWN_TYPES.includes(type) ? type : "other"}`;
}

// Translation key of the adapter's state.
function stateKey(status, adapter, connectedCount) {
    if (status === "initializing")
        return "bluetooth.starting";
    if (status !== "ready" || !adapter)
        return "bluetooth.unavailable";
    if (adapter.state === "blocked")
        return "bluetooth.blocked";
    if (!adapter.enabled)
        return "bluetooth.off";
    return connectedCount > 0 ? "bluetooth.connected" : "bluetooth.on";
}

// Translation key of a device's state.
function deviceKey(device) {
    if (!device)
        return "bluetooth.gone";
    if (["connecting", "connected", "disconnecting"].includes(device.state))
        return `bluetooth.device.${device.state}`;
    return device.paired ? "bluetooth.device.disconnected" : "bluetooth.device.new";
}

// Devices ordered by category, each with `header`: its category when it is the
// first of it, else "".
function rows(devices, byCategory) {
    let last = "";
    return byCategory(devices).map(device => {
        const header = device.category === last ? "" : device.category;
        last = device.category;
        return { device: device, header: header };
    });
}
