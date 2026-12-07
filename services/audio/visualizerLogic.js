.pragma library

// Pure logic of VisualizerService (P5-011): cava's configuration and its raw
// ASCII output, one frame per line ("12;250;0;...;").

// Bars cava reports (the lowest frequencies first).
const BARS = 24;
const MAX_VALUE = 1000;
const FRAMERATE = 30;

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

// The command: the configuration written to `path` (private), then cava.
function command(configText, path) {
    return ["sh", "-c", 'umask 077; mkdir -p "$(dirname "$2")" && printf "%s" "$1" > "$2" && exec cava -p "$2"', "sh", String(configText), String(path)];
}
