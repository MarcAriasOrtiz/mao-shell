.pragma library

// Displays from Settings (P5-031): the monitors Hyprland reports, the modes
// each one offers, and the `hl.monitor` calls that change them. Pure, so it
// can be unit tested; MonitorService runs the commands.
//
// A display setting, as kept in the configuration (`displays.monitors`):
//   { key, mode: "3440x1440@60.00", scale, x, y, transform }
// `key` is Hyprland's name for an output: "desc:<description>", which stays
// the same when the monitor changes port (a KVM), or the port's name when
// the description is empty or shared by two monitors.
//
// Checked in a nested Hyprland 0.57 (2026-12-22): `hl.monitor` through
// `hyprctl eval` applies at once and a configuration reload drops it; a mode
// the output does not offer can crash Hyprland, so only modes of
// `availableModes` are ever sent; a scale that does not divide the mode into
// whole pixels is replaced by the nearest that does, so only those are
// offered (scalesFor). Turning a monitor off is not offered: turning it on
// again the same way did not work.

const TRIAL_SECONDS = 15;
const MAX_MONITORS = 16;
const MAX_POSITION = 32768;
// Hyprland's scales are multiples of 1/120.
const SCALE_STEPS = 120;
const MIN_SCALE = 0.5;
const MAX_SCALE = 3;
// The least room, in scaled pixels, that Settings still fits in.
const MIN_LOGICAL = { width: 640, height: 360 };

// "3440x1440@60.00Hz" (with or without "Hz") as { width, height, refresh,
// mode } with mode "3440x1440@60.00", or null.
function parseMode(text) {
    const m = /^(\d{2,5})x(\d{2,5})@(\d{1,4}(?:\.\d{1,6})?)(?:Hz)?$/.exec(String(text ?? ""));
    return m ? { width: Number(m[1]), height: Number(m[2]), refresh: Number(m[3]), mode: `${m[1]}x${m[2]}@${m[3]}` } : null;
}

// A key that can be written into Lua and kept: "" when unusable.
function validKey(key) {
    // eslint-disable-next-line no-control-regex
    return typeof key === "string" && key.length >= 1 && key.length <= 200 && key !== "desc:" && !/[\u0000-\u001f\u007f]/.test(key);
}

function isInt(n, max) {
    return Number.isInteger(n) && Math.abs(n) <= max;
}

// The offered mode nearest in refresh rate to what is on now, or null when
// the size is not one of the offered ones (a nested window).
function currentMode(modes, width, height, refresh) {
    let best = null;
    for (const m of modes) {
        if (m.width === width && m.height === height && (best === null || Math.abs(m.refresh - refresh) < Math.abs(best.refresh - refresh)))
            best = m;
    }
    return best;
}

// The monitors of `hyprctl -j monitors all`, or null when the text is not
// that list: [{ key, name, description, disabled, mirrored, focused, modes,
// mode, scale, x, y, transform }]; `mode` is "" when the current one is not
// among `modes` (parseMode's objects, in Hyprland's order).
function parseMonitors(text) {
    let list;
    try {
        list = JSON.parse(text);
    } catch (e) {
        return null;
    }
    if (!Array.isArray(list))
        return null;
    const out = [];
    for (const m of list.slice(0, MAX_MONITORS)) {
        if (typeof m?.name !== "string" || !/^[A-Za-z0-9_.-]{1,64}$/.test(m.name))
            continue;
        const description = typeof m.description === "string" ? m.description.trim() : "";
        const modes = [];
        for (const raw of Array.isArray(m.availableModes) ? m.availableModes : []) {
            const mode = parseMode(raw);
            if (mode !== null && !modes.some(o => o.mode === mode.mode))
                modes.push(mode);
        }
        const shared = description !== "" && list.filter(o => String(o?.description ?? "").trim() === description).length > 1;
        const byDescription = `desc:${description}`;
        out.push({
            key: description !== "" && !shared && validKey(byDescription) ? byDescription : m.name,
            name: m.name,
            description: description,
            disabled: m.disabled === true,
            mirrored: typeof m.mirrorOf === "string" && m.mirrorOf !== "none" && m.mirrorOf !== "",
            focused: m.focused === true,
            modes: modes,
            mode: currentMode(modes, m.width, m.height, m.refreshRate)?.mode ?? "",
            scale: typeof m.scale === "number" ? m.scale : 1,
            x: Number.isInteger(m.x) ? m.x : 0,
            y: Number.isInteger(m.y) ? m.y : 0,
            transform: Number.isInteger(m.transform) ? m.transform : 0
        });
    }
    return out;
}

// The offered modes by size, largest first, each with its rates from the
// highest: [{ size: "3440x1440", width, height, rates: [{ refresh, mode }] }].
function resolutions(modes) {
    const out = [];
    for (const m of modes ?? []) {
        const size = `${m.width}x${m.height}`;
        let r = out.find(o => o.size === size);
        if (!r) {
            r = { size: size, width: m.width, height: m.height, rates: [] };
            out.push(r);
        }
        r.rates.push({ refresh: m.refresh, mode: m.mode });
    }
    for (const r of out)
        r.rates.sort((a, b) => b.refresh - a.refresh);
    return out.sort((a, b) => b.width * b.height - a.width * a.height || b.width - a.width);
}

// The mode of `size` ("1920x1080") whose rate is nearest to `refresh`; ""
// when it is not offered.
function modeForSize(modes, size, refresh) {
    const m = parseMode(`${size}@1`);
    return m === null ? "" : currentMode(modes ?? [], m.width, m.height, refresh)?.mode ?? "";
}

// "3440 × 1440, 60 Hz" of a mode.
function modeLabel(text) {
    const m = parseMode(text);
    return m === null ? "" : `${m.width} × ${m.height}, ${m.refresh} Hz`;
}

// The scales that divide a mode into whole pixels and leave enough room.
function scalesFor(modeText) {
    const m = parseMode(modeText);
    if (m === null)
        return [];
    const out = [];
    for (let n = SCALE_STEPS * MIN_SCALE; n <= SCALE_STEPS * MAX_SCALE; n++) {
        const w = m.width * SCALE_STEPS, h = m.height * SCALE_STEPS;
        // A scale of 1 is always there, so a small mode can still be used.
        if (n === SCALE_STEPS || (w % n === 0 && h % n === 0
            && Math.min(w, h) / n >= MIN_LOGICAL.height && Math.max(w, h) / n >= MIN_LOGICAL.width))
            out.push(n / SCALE_STEPS);
    }
    return out;
}

function sameScale(a, b) {
    return Math.abs(a - b) < 0.005;
}

// The scale of scalesFor(modeText) nearest to `scale`.
function nearestScale(modeText, scale) {
    return scalesFor(modeText).reduce((best, s) => Math.abs(s - scale) < Math.abs(best - scale) ? s : best, 1);
}

// A kept display setting, checked, or null.
function checkSetting(raw) {
    const mode = parseMode(raw?.mode);
    if (mode === null || !validKey(raw.key) || !isInt(raw.x, MAX_POSITION) || !isInt(raw.y, MAX_POSITION)
        || !Number.isInteger(raw.transform) || raw.transform < 0 || raw.transform > 7 || typeof raw.scale !== "number")
        return null;
    const scale = scalesFor(mode.mode).find(s => sameScale(s, raw.scale));
    return scale === undefined ? null : { key: raw.key, mode: mode.mode, scale: scale, x: raw.x, y: raw.y, transform: raw.transform };
}

// The valid settings of the configuration, one per key (the last one):
// { settings, dropped }.
function settingsFrom(value) {
    const list = Array.isArray(value) ? value : [];
    const out = [];
    let dropped = 0;
    for (const raw of list.slice(-MAX_MONITORS)) {
        const s = checkSetting(raw);
        if (s === null) {
            dropped++;
            continue;
        }
        const at = out.findIndex(o => o.key === s.key);
        if (at >= 0)
            out[at] = s;
        else
            out.push(s);
    }
    return { settings: out, dropped: dropped };
}

// What a monitor has now as a setting, or null when its mode is not one it
// offers.
function settingOf(monitor) {
    if (!monitor || monitor.mode === "")
        return null;
    return { key: monitor.key, mode: monitor.mode, scale: monitor.scale, x: monitor.x, y: monitor.y, transform: monitor.transform };
}

// The setting `change` (any of mode, scale, x, y, transform) makes of what
// `monitor` has now: { setting, error }. error: "disabled", "mirrored",
// "mode" (not offered), "value". A scale that was not asked for follows the
// new mode to the nearest one it can have.
function changed(monitor, change) {
    if (!monitor || monitor.disabled)
        return { setting: null, error: "disabled" };
    if (monitor.mirrored)
        return { setting: null, error: "mirrored" };
    const mode = change?.mode ?? monitor.mode;
    if (!monitor.modes.some(m => m.mode === mode))
        return { setting: null, error: "mode" };
    const setting = checkSetting({
        key: monitor.key,
        mode: mode,
        scale: change?.scale ?? nearestScale(mode, monitor.scale),
        x: change?.x ?? monitor.x,
        y: change?.y ?? monitor.y,
        transform: change?.transform ?? monitor.transform
    });
    return setting === null ? { setting: null, error: "value" } : { setting: setting, error: "" };
}

// Whether `monitor` already has `setting`.
function matches(monitor, setting) {
    return monitor.mode === setting.mode && sameScale(monitor.scale, setting.scale)
        && monitor.x === setting.x && monitor.y === setting.y && monitor.transform === setting.transform;
}

// The kept settings to apply now: those of connected monitors that have
// something else and offer the mode.
function pending(monitors, settings) {
    return (settings ?? []).filter(s => {
        const m = (monitors ?? []).find(o => o.key === s.key);
        return m !== undefined && !m.disabled && !m.mirrored && m.modes.some(o => o.mode === s.mode) && !matches(m, s);
    });
}

// `settings` with `setting` in place of the one of its key.
function withSetting(settings, setting) {
    return (settings ?? []).filter(s => s.key !== setting.key).concat([setting]).slice(-MAX_MONITORS);
}

function luaString(text) {
    return `"${String(text).replace(/\\/g, "\\\\").replace(/"/g, "\\\"")}"`;
}

// The Lua that applies settings (from checkSetting or settingOf): one
// expression for `hyprctl eval`, or "" when there is none or one is invalid.
function lua(settings) {
    const calls = [];
    for (const s of settings ?? []) {
        const mode = parseMode(s?.mode);
        if (mode === null || !validKey(s.key) || typeof s.scale !== "number" || !(s.scale >= 0.1 && s.scale <= 10)
            || !isInt(s.x, MAX_POSITION) || !isInt(s.y, MAX_POSITION) || !Number.isInteger(s.transform) || s.transform < 0 || s.transform > 7)
            return "";
        calls.push(`hl.monitor({ output = ${luaString(s.key)}, mode = ${luaString(mode.mode)}, position = "${s.x}x${s.y}", `
            + `scale = ${Number(s.scale.toFixed(6))}, transform = ${s.transform} })`);
    }
    return calls.length === 0 ? "" : `(function() ${calls.join(" ")} end)()`;
}

// CommandRunner takes at most 64 arguments of 4096 characters: what is
// longer goes in pieces.
const PIECE = 3500;

// `parts` joined into as few pieces of at most PIECE characters as they fit.
function joined(parts, separator) {
    const out = [];
    for (const part of parts) {
        if (out.length > 0 && out[out.length - 1].length + part.length < PIECE)
            out[out.length - 1] += separator + part;
        else
            out.push(part);
    }
    return out;
}

// Each argument is one eval; an answer per line. hyprctl fails when Hyprland
// refuses a value, which the answers tell.
const EVAL_SCRIPT = 'for l in "$@"; do hyprctl eval "$l"; echo; done; true';

// The command that runs Lua `calls`, in as few evals as they fit.
function evalCommand(calls) {
    return ["sh", "-c", EVAL_SCRIPT, "sh"].concat(joined(calls, " ").map(c => `(function() ${c} end)()`));
}

function evalWorked(stdout) {
    const lines = String(stdout ?? "").split("\n").map(l => l.trim()).filter(l => l !== "");
    return lines.length > 0 && lines.every(l => l === "ok");
}

// --- The trial ----------------------------------------------------------------
//
// A change is on trial until it is kept. A process outside the shell counts
// the seconds, so the old mode comes back even if mao-shell stops. The token
// file decides who ends the trial: whoever moves it away (one `mv` can win).

// $1 token file, $2 seconds, $3 the change's Lua, $4 the old mode's Lua.
// The watchdog starts before the change is applied. Prints eval's answer.
const TRIAL_SCRIPT = 'command -v setsid >/dev/null || exit 3; umask 077; mkdir -p "${1%/*}" && : > "$1" || exit 1; '
    + 'setsid sh -c \'sleep "$2"; mv -- "$1" "$1.back" 2>/dev/null || exit 0; rm -f -- "$1.back"; '
    + 'for i in 1 2 3; do [ "$(timeout 5 hyprctl eval "$3")" = ok ] && exit 0; sleep 1; done\' '
    + 'sh "$1" "$2" "$4" </dev/null >/dev/null 2>&1 & '
    + 'timeout 4 hyprctl eval "$3"';

// $1 token file: ends the trial keeping the change; fails when it is over.
const KEEP_SCRIPT = 'mv -- "$1" "$1.keep" 2>/dev/null && rm -f -- "$1.keep"';

// $1 token file, $2 the old mode's Lua: ends the trial putting it back now.
// When the watchdog has already ended it, nothing is left to do.
const BACK_SCRIPT = 'mv -- "$1" "$1.back" 2>/dev/null || exit 0; rm -f -- "$1.back"; timeout 4 hyprctl eval "$2"';

// The modes monitors had before mao-shell changed any, from the state file:
// valid ones only.
function parseOriginals(text) {
    let list;
    try {
        list = JSON.parse(text || "[]");
    } catch (e) {
        return [];
    }
    return (Array.isArray(list) ? list : []).filter(s => lua([s]) !== "");
}

// `originals` with those of the monitors it does not have yet.
function withOriginals(originals, monitors) {
    return (originals ?? []).concat((monitors ?? []).filter(m => !m.disabled && !(originals ?? []).some(o => o.key === m.key))
        .map(settingOf).filter(s => s !== null));
}
