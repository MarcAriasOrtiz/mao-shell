.pragma library

// Pure logic of the General Dashboard (COMPONENT_SPECS.md §21.4).

// Quick actions in display order. Each is offered only when its integration
// exists (caps: { lock, screenshot, doNotDisturb, settings, editBars }
// booleans): lock screen comes with Phase 5 and screenshots with P4-022;
// settings (the settings window, P4-019) and editing the bars (Desktop Edit
// Mode, P4-020) are always there. Returns [{ name, icon }].
function quickActions(caps) {
    const all = [
        { name: "lock", icon: "lock" },
        { name: "screenshot", icon: "camera" },
        { name: "screenshotFolder", icon: "folder" },
        { name: "doNotDisturb", icon: "bell-off" },
        { name: "editBars", icon: "edit" },
        { name: "settings", icon: "settings" }
    ];
    return all.filter(a => !!caps?.[a.name]);
}

// Connected Bluetooth devices, at most `max`, with the rest counted:
// { shown: [{ name, icon, battery }], more }.
function connectedDevices(devices, max) {
    const connected = (devices ?? []).filter(d => d && d.connected);
    return { shown: connected.slice(0, max), more: Math.max(0, connected.length - max) };
}

// The primary connection's IPv4 address, else its IPv6 one, else ""
// (NetworkService.primary, with addresses already without prefix).
function address(primary) {
    return String(primary?.ipv4 || primary?.ipv6 || "");
}
