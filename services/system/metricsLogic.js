.pragma library

// Parsing for SystemMetricsService (COMPONENT_SPECS.md §10). Pure: every
// function receives file or command output as text, so it can be unit tested
// with captured samples.

// /proc/stat: the aggregate "cpu" line as { total, idle } jiffies, or null.
// idle includes iowait. Counters are cumulative since boot.
function parseCpuStat(text) {
    const line = String(text ?? "").split("\n").find(l => /^cpu\s/.test(l));
    return line ? parseCpuLine(line) : null;
}

// /proc/stat: { <core number>: { total, idle } } for every online core.
function parseCoreStat(text) {
    const cores = {};
    for (const line of String(text ?? "").split("\n")) {
        const match = /^cpu(\d+)\s/.exec(line);
        const sample = match ? parseCpuLine(line) : null;
        if (sample !== null)
            cores[match[1]] = sample;
    }
    return cores;
}

// [{ core, usage }] between two parseCoreStat samples, in core order. A core
// that was offline in either one is left out.
function coreUsage(previous, current) {
    if (!previous || !current)
        return [];
    return Object.keys(current).map(Number).sort((a, b) => a - b)
        .map(core => ({ core: core, usage: cpuUsage(previous[core], current[core]) }))
        .filter(c => c.usage !== null);
}

function parseCpuLine(line) {
    const fields = line.trim().split(/\s+/).slice(1).map(Number);
    if (fields.length < 4 || fields.some(n => !Number.isFinite(n) || n < 0))
        return null;
    // user nice system idle iowait irq softirq steal [guest guest_nice]; guest
    // time is already counted in user and nice.
    const counted = fields.slice(0, 8);
    const total = counted.reduce((sum, n) => sum + n, 0);
    const idle = fields[3] + (fields[4] ?? 0);
    return { total: total, idle: idle };
}

// CPU usage in percent between two parseCpuStat samples, or null when it
// cannot be computed (first sample, counters reset).
function cpuUsage(previous, current) {
    if (!previous || !current)
        return null;
    const total = current.total - previous.total;
    const idle = current.idle - previous.idle;
    if (total <= 0 || idle < 0 || idle > total)
        return null;
    return round1(100 * (total - idle) / total);
}

// /proc/meminfo: { totalKb, availableKb, usedKb, usedPercent }, or null.
function parseMeminfo(text) {
    const values = {};
    for (const line of String(text ?? "").split("\n")) {
        const match = /^(\w+):\s+(\d+)\s*kB/.exec(line);
        if (match)
            values[match[1]] = Number(match[2]);
    }
    const total = values.MemTotal;
    const available = values.MemAvailable;
    if (!(total > 0) || available === undefined || available > total)
        return null;
    return { totalKb: total, availableKb: available, usedKb: total - available, usedPercent: round1(100 * (total - available) / total) };
}

// nvidia-smi --query-gpu=index,name,utilization.gpu,memory.used,memory.total,temperature.gpu
//            (and fan.speed) --format=csv,noheader,nounits
// One GPU per line: { index, name, utilization, memoryUsedMiB, memoryTotalMiB,
// temperature, fanPercent }. Fields nvidia-smi reports as "[N/A]" or "[Not Supported]"
// are null. Malformed lines are skipped.
const GPU_QUERY = "index,name,utilization.gpu,memory.used,memory.total,temperature.gpu,fan.speed";

function parseNvidiaSmi(text) {
    const gpus = [];
    for (const line of String(text ?? "").split("\n")) {
        if (line.trim() === "")
            continue;
        const f = line.split(",").map(s => s.trim());
        if (f.length !== 7 || !/^\d+$/.test(f[0]))
            continue;
        gpus.push({
            index: Number(f[0]),
            name: f[1],
            utilization: number(f[2]),
            memoryUsedMiB: number(f[3]),
            memoryTotalMiB: number(f[4]),
            temperature: number(f[5]),
            fanPercent: number(f[6])
        });
    }
    return gpus;
}

// Output of HWMON_SCRIPT: "<path>:<content>" lines for every hwmon chip's
// name, temp* and fan* label and input file. parseHwmonListing returns the
// temperature sensors, parseFans the fans:
// [{ chip, index, label, inputPath, celsius }] ordered by chip path and index.
// A fixed script (no interpolated values): `find` cannot walk sysfs reliably
// (symlink loops), so the shell expands the globs and grep prints each file.
const HWMON_SCRIPT = 'grep -Hs "" /sys/class/hwmon/hwmon*/name /sys/class/hwmon/hwmon*/temp*_label /sys/class/hwmon/hwmon*/temp*_input /sys/class/hwmon/hwmon*/fan*_label /sys/class/hwmon/hwmon*/fan*_input; exit 0';

function parseHwmonListing(text) {
    const chips = {};
    for (const line of String(text ?? "").split("\n")) {
        const match = /^(\/sys\/class\/hwmon\/hwmon\d+)\/(name|temp(\d+)_(label|input)):(.*)$/.exec(line);
        if (!match)
            continue;
        const dir = match[1];
        const chip = chips[dir] ?? (chips[dir] = { name: "", temps: {} });
        if (match[2] === "name") {
            chip.name = match[5].trim();
            continue;
        }
        const index = Number(match[3]);
        const temp = chip.temps[index] ?? (chip.temps[index] = { label: "", input: "", value: null });
        if (match[4] === "label")
            temp.label = match[5].trim();
        else {
            temp.input = `${dir}/temp${index}_input`;
            temp.value = parseMilliCelsius(match[5]);
        }
    }
    const sensors = [];
    for (const dir of Object.keys(chips).sort(byHwmonNumber)) {
        const chip = chips[dir];
        for (const index of Object.keys(chip.temps).map(Number).sort((a, b) => a - b)) {
            const temp = chip.temps[index];
            if (temp.input === "")
                continue;
            sensors.push({ chip: chip.name, index: index, label: temp.label, inputPath: temp.input, celsius: temp.value });
        }
    }
    return sensors;
}

// The fans of the same output: [{ id, label, inputPath }]. label is "" when the
// chip gives none.
function parseFans(text) {
    const fans = {};
    for (const line of String(text ?? "").split("\n")) {
        const match = /^((\/sys\/class\/hwmon\/hwmon\d+)\/fan(\d+))_(label|input):(.*)$/.exec(line);
        if (!match)
            continue;
        const fan = fans[match[1]] ?? (fans[match[1]] = { dir: match[2], number: Number(match[3]), label: "", input: "" });
        if (match[4] === "label")
            fan.label = match[5].trim();
        else
            fan.input = `${match[1]}_input`;
    }
    return Object.values(fans).filter(f => f.input !== "")
        .sort((a, b) => byHwmonNumber(a.dir, b.dir) || a.number - b.number)
        .map(f => ({ id: f.input, label: f.label, inputPath: f.input }));
}

// A fan*_input value in RPM, or null.
function parseRpm(text) {
    const value = String(text ?? "").trim();
    return /^\d+$/.test(value) ? Number(value) : null;
}

// The sensors shown by default, as [{ id, kind, label, inputPath }]:
//   cpu  - coretemp "Package id 0", else k10temp "Tctl"/"Tdie", else zenpower
//          "Tdie", else the first acpitz sensor;
//   disk - each NVMe drive's "Composite" (else its first sensor);
//   gpu  - amdgpu "edge" (NVIDIA temperatures come from nvidia-smi).
// Other sensors (board, chipset) stay available in the full list only.
function selectSensors(sensors) {
    const list = Array.isArray(sensors) ? sensors : [];
    const out = [];
    const cpu = find(list, "coretemp", ["Package id 0"]) ?? find(list, "k10temp", ["Tctl", "Tdie"])
        ?? find(list, "zenpower", ["Tdie"]) ?? list.find(s => s.chip === "acpitz") ?? null;
    if (cpu)
        out.push({ id: "cpu", kind: "cpu", label: "CPU", inputPath: cpu.inputPath });
    const drives = {};
    for (const s of list.filter(s => s.chip === "nvme")) {
        const dir = s.inputPath.slice(0, s.inputPath.lastIndexOf("/"));
        if (!drives[dir] || s.label === "Composite")
            drives[dir] = s;
    }
    Object.keys(drives).sort(byHwmonNumber).forEach((dir, i) => {
        out.push({ id: `nvme${i}`, kind: "disk", label: Object.keys(drives).length > 1 ? `NVMe ${i + 1}` : "NVMe", inputPath: drives[dir].inputPath });
    });
    const amd = find(list, "amdgpu", ["edge"]);
    if (amd)
        out.push({ id: "gpu", kind: "gpu", label: "GPU", inputPath: amd.inputPath });
    return out;
}

// A hwmon temp*_input value (millidegrees) in °C, or null.
function parseMilliCelsius(text) {
    const value = String(text ?? "").trim();
    if (!/^-?\d+$/.test(value))
        return null;
    return round1(Number(value) / 1000);
}

function find(list, chip, labels) {
    for (const label of labels) {
        const hit = list.find(s => s.chip === chip && s.label === label);
        if (hit)
            return hit;
    }
    return null;
}

function byHwmonNumber(a, b) {
    return Number(/(\d+)$/.exec(a)?.[1] ?? 0) - Number(/(\d+)$/.exec(b)?.[1] ?? 0);
}

function number(text) {
    return /^-?\d+(\.\d+)?$/.test(text) ? Number(text) : null;
}

function round1(value) {
    return Math.round(value * 10) / 10;
}

// Samples kept for the history graphs (P5-024): about two minutes at the
// default interval.
const HISTORY_LENGTH = 60;

// `list` with `value` (a percent, rounded to one decimal) added at the end,
// at most `max` long; `list` itself when the value is not a number.
function pushHistory(list, value, max) {
    const current = Array.isArray(list) ? list : [];
    if (typeof value !== "number" || !Number.isFinite(value))
        return current;
    const next = current.concat([round1(Math.max(0, Math.min(100, value)))]);
    const keep = Math.max(1, Math.floor(max) || HISTORY_LENGTH);
    return next.length > keep ? next.slice(next.length - keep) : next;
}

// The highest utilization of the GPUs, or null.
function gpuPercent(gpus) {
    const used = (gpus ?? []).map(g => g?.utilization).filter(v => typeof v === "number" && Number.isFinite(v));
    return used.length > 0 ? Math.max.apply(null, used) : null;
}
