.pragma library

// Pure logic for PowerService (COMPONENT_SPECS.md §21.7).

// UPower's Device.State values.
const STATES = ["unknown", "charging", "discharging", "empty", "full", "pendingCharge", "pendingDischarge"];

function stateName(value) {
    return STATES[Number(value)] ?? "unknown";
}

// The battery seen by the panel, from the laptop batteries
// [{ percent, state, timeToEmpty, timeToFull }] (percent 0..100, times in
// seconds, state a STATES name) and UPower's display device (the same
// fields, combined over every battery). null without a battery.
function battery(batteries, display, onBattery) {
    const list = (batteries ?? []).filter(b => b);
    if (list.length === 0)
        return null;
    const source = list.length > 1 && display ? display : list[0];
    const percent = Math.max(0, Math.min(100, Math.round(Number(source.percent) || 0)));
    const state = source.state ?? "unknown";
    const seconds = value => Number(value) > 0 ? Math.round(Number(value)) : 0;
    return {
        percent: percent,
        state: state,
        charging: state === "charging" || state === "pendingCharge",
        onBattery: onBattery === true,
        timeToEmpty: state === "discharging" ? seconds(source.timeToEmpty) : 0,
        timeToFull: state === "charging" ? seconds(source.timeToFull) : 0,
        count: list.length
    };
}

// Alert level of a battery: "critical", "low" or "none". Only while running on
// the battery and not charging.
function alertLevel(battery, low, critical) {
    if (!battery || !battery.onBattery || battery.charging)
        return "none";
    const lowAt = clampPercent(low, 15);
    const criticalAt = Math.min(clampPercent(critical, 5), lowAt);
    if (battery.percent <= criticalAt)
        return "critical";
    return battery.percent <= lowAt ? "low" : "none";
}

// Whether moving from `previous` to `next` should alert: only into a worse
// level. Going back to "none" re-arms both.
function shouldAlert(previous, next) {
    const rank = { none: 0, low: 1, critical: 2 };
    return (rank[next] ?? 0) > (rank[previous] ?? 0);
}

function clampPercent(value, fallback) {
    const n = Number(value);
    return Number.isFinite(n) && n >= 0 && n <= 100 ? Math.round(n) : fallback;
}

// Seconds → { hours, minutes }, or null for nothing known.
function duration(seconds) {
    const s = Number(seconds);
    if (!(s > 0))
        return null;
    const minutes = Math.max(1, Math.round(s / 60));
    return { hours: Math.floor(minutes / 60), minutes: minutes % 60 };
}

// notify-send arguments of a battery alert. Text comes translated.
function alertCommand(level, title, body) {
    return ["notify-send", "--app-name=mao-shell", `--urgency=${level === "critical" ? "critical" : "normal"}`,
        `--icon=${level === "critical" ? "battery-caution" : "battery-low"}`, "--", String(title), String(body)];
}
