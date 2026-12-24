.pragma library

// Pure logic of the Control Center (COMPONENT_SPECS.md §21.5–21.8).

// Ethernet devices of NetworkService.devices: [{ name, connected }].
function ethernet(devices) {
    return (devices ?? []).filter(d => d && d.type === "ethernet").map(d => ({ name: String(d.name ?? ""), connected: d.connected === true }));
}

// Icon of a PowerService battery.
function batteryIcon(battery) {
    return battery?.charging ? "battery-charging" : "battery";
}

// Translation key and arguments of the battery's second line: time left or
// to full when UPower knows it, else the state.
// duration: powerLogic.duration of the relevant time, or null.
function batteryDetail(battery, duration) {
    if (!battery)
        return { key: "", args: {} };
    if (duration !== null && (battery.state === "discharging" || battery.state === "charging"))
        return {
            key: battery.state === "discharging" ? "control.battery.timeLeft" : "control.battery.timeToFull",
            args: { hours: duration.hours, minutes: String(duration.minutes).padStart(2, "0") }
        };
    const known = ["charging", "discharging", "full", "empty", "pendingCharge", "pendingDischarge"];
    return { key: `control.battery.state.${known.includes(battery.state) ? battery.state : "unknown"}`, args: {} };
}

// The quick toggles at the top of the Control Center (P5-026), in order:
// [{ id, icon, key, on, available }]. `key` is the translation key of the
// name. A toggle whose service or hardware is missing stays in the row,
// dimmed (available false), so the row keeps its shape.
// state: { wifi: { present, enabled, hardwareEnabled }, bluetooth: { present,
// enabled, blocked }, dnd, keepAwake: { available, active }, mic: { present,
// muted }, animations }.
function toggles(state) {
    const s = state ?? {};
    const wifi = s.wifi ?? {};
    const bt = s.bluetooth ?? {};
    const awake = s.keepAwake ?? {};
    const mic = s.mic ?? {};
    const wifiOn = wifi.present === true && wifi.enabled === true;
    const btOn = bt.present === true && bt.enabled === true;
    const micMuted = mic.present === true && mic.muted === true;
    const game = s.animations === false;
    return [
        { id: "wifi", icon: wifiOn ? "wifi" : "wifi-off", key: "network.wifi", on: wifiOn,
          available: wifi.present === true && wifi.hardwareEnabled !== false },
        { id: "bluetooth", icon: btOn ? "bluetooth" : "bluetooth-off", key: "bluetooth.title", on: btOn,
          available: bt.present === true && bt.blocked !== true },
        { id: "dnd", icon: s.dnd === true ? "bell-off" : "bell", key: "dnd.title", on: s.dnd === true, available: true },
        { id: "keepAwake", icon: awake.active === true ? "coffee" : "coffee-off", key: "control.toggle.keepAwake",
          on: awake.available === true && awake.active === true, available: awake.available === true },
        { id: "mic", icon: micMuted ? "mic-muted" : "mic", key: "control.toggle.micMuted", on: micMuted,
          available: mic.present === true },
        { id: "game", icon: "gamepad", key: "control.toggle.game", on: game, available: true }
    ];
}

// Sections of mao-shell's settings the Control Center opens directly
// (P5-026), with their icons. A separate button opens Settings where it
// was left.
const SETTINGS_SHORTCUTS = [
    { section: "bars", icon: "dashboard" },
    { section: "wallpaper", icon: "image" },
    { section: "animations", icon: "gauge" },
    { section: "icons", icon: "edit" },
    { section: "shortcuts", icon: "keyboard" },
    { section: "notifications", icon: "bell" }
];

// What a block uses, shown after its title (P5-026): the backend's name
// while its service is ready, else "".
function backend(kind, ready) {
    if (ready !== true)
        return "";
    return ({ audio: "PipeWire", bluetooth: "BlueZ", network: "NetworkManager" })[kind] ?? "";
}
