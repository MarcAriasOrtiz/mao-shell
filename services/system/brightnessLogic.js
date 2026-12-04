.pragma library

// Pure logic for BrightnessService (COMPONENT_SPECS.md §21.6).

const NAME_PATTERN = /^[A-Za-z0-9_.:-]{1,64}$/;

// Lists "<device>/brightness:<n>" and "<device>/max_brightness:<n>" for every
// backlight under "$1/class/backlight". Nothing at all without a backlight.
const LIST_SCRIPT = 'cd "$1/class/backlight" 2>/dev/null || exit 0; grep -Hs "" */brightness */max_brightness; exit 0';

function isName(name) {
    return typeof name === "string" && NAME_PATTERN.test(name);
}

// The sysfs root: MAO_SHELL_SYSFS_ROOT when it is an absolute path without
// "..", else "/sys".
function sysfsRoot(env) {
    const value = String(env ?? "");
    return value.startsWith("/") && !value.split("/").includes("..") ? value.replace(/\/+$/, "") || "/" : "/sys";
}

// Output of LIST_SCRIPT → [{ name, value, max }] sorted by name; devices
// without a positive maximum are left out.
function parseListing(stdout) {
    const found = {};
    for (const line of String(stdout ?? "").split("\n")) {
        const match = /^([^/:]+)\/(brightness|max_brightness):\s*(\d+)\s*$/.exec(line);
        if (match === null || !isName(match[1]))
            continue;
        const device = found[match[1]] ?? (found[match[1]] = { name: match[1], value: null, max: null });
        device[match[2] === "brightness" ? "value" : "max"] = Number(match[3]);
    }
    return Object.values(found)
        .filter(d => d.value !== null && d.max !== null && d.max > 0)
        .map(d => ({ name: d.name, value: Math.min(d.value, d.max), max: d.max }))
        .sort((a, b) => a.name.localeCompare(b.name));
}

// Fraction 0..1 → raw value. Never 0 unless the device only has one step:
// a dark screen is not something a slider should do by accident.
function rawValue(fraction, max) {
    const f = Math.max(0, Math.min(1, Number(fraction) || 0));
    return Math.max(max > 1 ? 1 : 0, Math.round(f * max));
}

// logind's SetBrightness for the caller's session (no root needed).
function setCommand(name, value) {
    return ["busctl", "--system", "--timeout=5", "call", "org.freedesktop.login1",
        "/org/freedesktop/login1/session/auto", "org.freedesktop.login1.Session",
        "SetBrightness", "ssu", "backlight", name, String(value)];
}
