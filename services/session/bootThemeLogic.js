.pragma library
.import "../theme/themeLogic.js" as Theme

// Pure logic for BootThemeService (P5-037): what scripts/boot-theme.sh needs
// to make the boot menu's images, and what a terminal runs to apply them.

const STATUSES = ["missing", "off", "applied", "outdated"];
// A new one shows as "outdated" in Settings: raise it when the images change.
const DESIGN = 1;

// The pixels of the largest monitor in use, which rEFInd draws on with
// `resolution max`: from monitorLogic.parseMonitors.
function size(monitors) {
    let best = null;
    for (const m of monitors ?? []) {
        const found = /^(\d{3,5})x(\d{3,5})/.exec(m?.disabled ? "" : m?.mode ?? "");
        const now = found ? { width: Number(found[1]), height: Number(found[2]) } : null;
        if (now && (best === null || now.width * now.height > best.width * best.height))
            best = now;
    }
    return best ?? { width: 1920, height: 1080 };
}

// One "key=value" per line. look: { palette, highContrast, opacity, blur,
// size, background }.
function text(look) {
    const roles = Theme.mapPalette(look.palette, { highContrast: look.highContrast });
    const lines = [`design=${DESIGN}`];
    for (const role of ["surface", "text", "primary", "border"])
        lines.push(`${role}=${roles[role]}`);
    lines.push(`opacity=${Number(Number(look.opacity).toFixed(2))}`, `blur=${look.blur === true}`, `width=${look.size.width}`, `height=${look.size.height}`);
    // A name with a line break would be read as another value: no wallpaper.
    // eslint-disable-next-line no-control-regex
    const background = /[\u0000-\u001f]/.test(look.background ?? "") ? "" : look.background ?? "";
    lines.push(`background=${background}`);
    return lines.join("\n");
}

function status(output) {
    const word = String(output ?? "").trim();
    return STATUSES.includes(word) ? word : "error";
}

// `action`: "apply" or "revert". The window waits, so the result can be read.
function terminalCommand(script, action, look, message) {
    return ["sh", "-c", "bash \"$1\" \"$2\" --look \"$3\"; printf '\\n%s' \"$4\"; read -r _", "sh", script, action, look, message];
}
