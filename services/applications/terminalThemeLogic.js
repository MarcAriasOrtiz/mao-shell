.pragma library
.import "../theme/themeLogic.js" as Theme

// Pure logic for TerminalThemeService (P5-035): Mao-Term's desktop.toml from
// the applied palette and the `terminal` settings.

// The first line of a file written by mao-shell; one without it is not ours.
const MARKER = "# Written by mao-shell (Settings, Terminal). Changes here are lost.";
const MIN_TEXT_CONTRAST = 4.5;
const HIGH_TEXT_CONTRAST = 7;
const HUE_TOLERANCE = 20;
const FONT_LIMITS = [6, 40];
const OPACITY_LIMITS = [20, 100];

const TINT = 0.2;

function hueDistance(a, b) {
    const d = Math.abs(a - b) % 360;
    return Math.min(d, 360 - d);
}

// The palette's own colour of that hue, when it has one, else the stand-in.
function ansiColour(palette, reference, accent) {
    const wanted = Theme.hueSat(reference).hue;
    let best = "", distance = HUE_TOLERANCE;
    for (let i = 1; i < 16; i++) {
        const colour = palette[`color${i}`];
        const { hue, sat } = Theme.hueSat(colour);
        const d = hueDistance(hue, wanted);
        if (sat >= 0.3 && d <= distance) {
            best = colour;
            distance = d;
        }
    }
    return best !== "" ? best : Theme.mix(reference, accent, TINT);
}

// { background, foreground, cursor, selection, ansi: [16] } from a palette.
function colours(palette, highContrast) {
    const roles = Theme.mapPalette(palette, { highContrast: highContrast });
    const bg = palette.background, text = roles.text;
    const ratio = highContrast ? HIGH_TEXT_CONTRAST : MIN_TEXT_CONTRAST;
    const readable = c => Theme.ensureContrast(c, bg, text, ratio);
    const normal = Theme.TERMINAL_HUES.map(h => readable(ansiColour(palette, h, roles.accent)));
    const bright = normal.map(c => readable(Theme.mix(c, text, 0.3)));
    return {
        background: bg,
        foreground: text,
        cursor: roles.accent,
        selection: Theme.mix(bg, roles.accent, 0.3),
        ansi: [Theme.mix(bg, text, 0.12)].concat(normal, [readable(Theme.mix(text, bg, 0.15)), readable(Theme.mix(text, bg, 0.45))], bright, [text])
    };
}

function number(value, limits) {
    return typeof value === "number" && isFinite(value) && value >= 0 ? Math.max(limits[0], Math.min(limits[1], value)) : null;
}

// { follow, font, fontSize, opacity } from the settings; null and "" leave
// Mao-Term's own. The font falls back to the one chosen for numbers.
function settingsFrom(terminal, fonts) {
    const family = v => typeof v === "string" ? v.replace(/[\u0000-\u001f\u007f]+/g, "").trim().slice(0, 128) : "";
    return {
        follow: terminal?.follow !== false,
        font: family(terminal?.font) || family(fonts?.numbers),
        fontSize: number(terminal?.fontSize, FONT_LIMITS),
        opacity: number(terminal?.opacity, OPACITY_LIMITS)
    };
}

function quoted(text) {
    return `"${text.replace(/\\/g, "\\\\").replace(/"/g, "\\\"")}"`;
}

// The text of desktop.toml.
function toml(palette, settings, highContrast) {
    const c = colours(palette, highContrast);
    const lines = [MARKER, 'name = "mao-shell"', "", "[colors]"];
    for (const key of ["background", "foreground", "cursor", "selection"])
        lines.push(`${key} = "${c[key]}"`);
    lines.push(`ansi = [${c.ansi.map(a => `"${a}"`).join(", ")}]`);
    if (settings.font !== "" || settings.fontSize !== null)
        lines.push("", "[font]");
    if (settings.font !== "")
        lines.push(`family = ${quoted(settings.font)}`);
    if (settings.fontSize !== null)
        lines.push(`size = ${settings.fontSize}`);
    if (settings.opacity !== null)
        lines.push("", "[window]", `opacity = ${settings.opacity / 100}`);
    return lines.join("\n");
}

// Arguments: "write" or "remove", Mao-Term's folder, MARKER, the text. Prints
// what it did: "applied", "off", "missing" (no Mao-Term that reads the file)
// or "foreign" (somebody else's desktop.toml, left alone).
const SCRIPT = `file="$2/desktop.toml"
if [ -e "$file" ] && [ "$(head -n 1 -- "$file")" != "$3" ]; then echo foreign; exit 0; fi
if [ "$1" = remove ]; then rm -f -- "$file" && echo off; exit; fi
for t in mao-term "$HOME/.local/bin/mao-term"; do
    p=$(command -v -- "$t" 2>/dev/null) && grep -qaF desktop.toml -- "$p" && break
    p=
done
[ -n "$p" ] || { echo missing; exit 0; }
if [ "$(cat -- "$file" 2>/dev/null)" != "$4" ]; then
    mkdir -p -- "$2" && printf '%s\\n' "$4" >"$file.tmp" && mv -f -- "$file.tmp" "$file" || exit 1
fi
echo applied`;

function command(directory, text) {
    return ["sh", "-c", SCRIPT, "sh", text === "" ? "remove" : "write", directory, MARKER, text];
}
