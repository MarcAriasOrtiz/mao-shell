.pragma library

// Indicators and formatting of the performance widget. Pure.

function isNumber(value) {
    return typeof value === "number" && isFinite(value);
}

// The bar indicators with a value, in order: [{ name, icon, percent }].
// shown: { cpu, memory, gpu } booleans from the settings.
function indicators(shown, cpuUsage, memory, gpus) {
    const out = [];
    if (shown.cpu && isNumber(cpuUsage))
        out.push({ name: "cpu", icon: "cpu", percent: Math.round(cpuUsage) });
    if (shown.memory && memory && isNumber(memory.usedPercent))
        out.push({ name: "memory", icon: "memory", percent: Math.round(memory.usedPercent) });
    const used = (gpus ?? []).map(g => g.utilization).filter(isNumber);
    if (shown.gpu && used.length > 0)
        out.push({ name: "gpu", icon: "gpu", percent: Math.round(Math.max.apply(null, used)) });
    return out;
}

// A size in KiB or MiB as GiB with one decimal, in the locale.
function gib(value, unit, locale) {
    const divisor = unit === "kib" ? 1048576 : 1024;
    return `${Number(value / divisor).toLocaleString(locale, "f", 1)} GiB`;
}

// The first temperature of a kind, or null.
function temperature(list, kind) {
    const hit = (list ?? []).find(t => t.kind === kind && isNumber(t.celsius));
    return hit ? hit.celsius : null;
}

function celsius(value) {
    return isNumber(value) ? `${Math.round(value)} °C` : "";
}
