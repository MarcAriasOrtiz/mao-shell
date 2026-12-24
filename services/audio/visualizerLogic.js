.pragma library

// Pure logic of VisualizerService (P5-011): cava's configuration and its raw
// ASCII output, one frame per line ("12;250;0;...;").

// Bars cava reports (the lowest frequencies first).
const BARS = 24;
const MAX_VALUE = 1000;
const FRAMERATE = 30;
// Loudness values kept for the travelling wave (newest first): about one
// second, the time a wave takes to cross its region.
const HISTORY = 32;

// cava's configuration: system output through PipeWire, mono, raw ASCII
// values 0..MAX_VALUE on stdout. sensitivity in percent; smoothing 0..100
// (cava's noise reduction).
function config(sensitivity, smoothing) {
    const sens = Math.max(10, Math.min(300, Math.round(Number(sensitivity) || 100)));
    const raw = Number(smoothing);
    const noise = Math.max(0, Math.min(100, Math.round(Number.isFinite(raw) ? raw : 77)));
    return [
        "[general]",
        `bars = ${BARS}`,
        `framerate = ${FRAMERATE}`,
        "autosens = 1",
        `sensitivity = ${sens}`,
        "[input]",
        "method = pipewire",
        "source = auto",
        "[output]",
        "method = raw",
        "raw_target = /dev/stdout",
        "data_format = ascii",
        `ascii_max_range = ${MAX_VALUE}`,
        "bar_delimiter = 59",
        "frame_delimiter = 10",
        "channels = mono",
        "mono_option = average",
        "[smoothing]",
        `noise_reduction = ${noise}`,
        ""
    ].join("\n");
}

// Values 0..1 of one output line, or null for a line that is not a frame.
function parseFrame(line) {
    const parts = String(line ?? "").trim().split(";").filter(p => p !== "");
    if (parts.length !== BARS)
        return null;
    const out = [];
    for (const p of parts) {
        const n = Number(p);
        if (!Number.isFinite(n))
            return null;
        out.push(Math.max(0, Math.min(1, n / MAX_VALUE)));
    }
    return out;
}

// Lifts quiet sound (speech, soft music) so the bars still move: each frame
// divided by a running peak that follows the loudest value at once and falls
// slowly (`decay` per frame), never below `floor`, then a gentle curve.
// Returns { values, peak }; `peak` goes into the next call.
function gain(values, peak, decay, floor) {
    const vals = Array.isArray(values) ? values : [];
    const top = vals.reduce((m, v) => Math.max(m, Number(v) || 0), 0);
    const d = Number.isFinite(decay) ? decay : 0.98;
    const f = Number.isFinite(floor) ? floor : 0.15;
    const p = Math.max(top, (Number(peak) || 0) * d, f);
    return { values: vals.map(v => Math.pow(Math.max(0, Math.min(1, (Number(v) || 0) / p)), 0.8)), peak: p };
}

// Loudness of one frame, 0..1, weighted toward the lowest frequencies (the
// beat): 60 % the first third of the bars, 40 % all of them.
function level(values) {
    const vals = Array.isArray(values) ? values.map(v => Math.max(0, Math.min(1, Number(v) || 0))) : [];
    if (vals.length === 0)
        return 0;
    const third = Math.max(1, Math.round(vals.length / 3));
    const mean = list => list.reduce((s, v) => s + v, 0) / list.length;
    return 0.6 * mean(vals.slice(0, third)) + 0.4 * mean(vals);
}

// The loudness history with `value` added in front, at most HISTORY long.
function pushHistory(history, value) {
    const prev = Array.isArray(history) ? history : [];
    return [Math.max(0, Math.min(1, Number(value) || 0))].concat(prev).slice(0, HISTORY);
}

// The command: the configuration written to `path` (private), then cava.
function command(configText, path) {
    return ["sh", "-c", 'umask 077; mkdir -p "$(dirname "$2")" && printf "%s" "$1" > "$2" && exec cava -p "$2"', "sh", String(configText), String(path)];
}
