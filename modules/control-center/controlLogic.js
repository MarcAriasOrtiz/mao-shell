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
