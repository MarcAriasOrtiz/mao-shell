.pragma library

// Screenshots with the installed flameshot (COMPONENT_SPECS.md §24). Pure
// helpers, so they can be tested. mao-shell never changes flameshot's own
// configuration: the destination folder and clipboard copy are passed as
// arguments of each capture.

// "region": flameshot's own selection, with its drawing and colour tools;
// "full": every monitor at once.
const MODES = ["region", "full"];

// Creates the folder $1, then runs flameshot with the remaining arguments.
// Exit 2: the folder could not be created.
const CAPTURE_SCRIPT = 'mkdir -p -- "$1" || exit 2; shift; exec flameshot "$@"';

// Creates the folder $1 and opens it with the default file manager.
const OPEN_SCRIPT = 'mkdir -p -- "$1" || exit 2; exec xdg-open "$1"';

// "~" and "~/..." expanded; "" for anything that is not an absolute path or
// has control characters.
function expandPath(path, home) {
    let p = String(path ?? "").trim();
    if (p === "~")
        p = String(home ?? "");
    else if (p.startsWith("~/"))
        p = `${String(home ?? "").replace(/\/+$/, "")}/${p.slice(2)}`;
    // eslint-disable-next-line no-control-regex
    if (!p.startsWith("/") || /[\u0000-\u001f\u007f]/.test(p))
        return "";
    return p.length > 1 ? p.replace(/\/+$/, "") : p;
}

// The destination folder: the setting, else "Screenshots" in the user's
// pictures folder (xdg-user-dir PICTURES), else in ~/Pictures. "" when
// there is no usable folder.
function folderFor(setting, pictures, home) {
    const own = expandPath(setting, home);
    if (own !== "")
        return own;
    if (String(setting ?? "").trim() !== "")
        return "";
    const base = expandPath(pictures, home) || expandPath("~/Pictures", home);
    return base === "" ? "" : `${base}/Screenshots`;
}

// flameshot's arguments for a capture, or null for an unknown mode or no
// folder. delayMs is clamped to 0..10000.
function captureArgs(mode, folder, copy, delayMs) {
    if (!MODES.includes(mode) || String(folder ?? "") === "")
        return null;
    const delay = Math.max(0, Math.min(10000, Math.round(Number(delayMs) || 0)));
    const args = [mode === "region" ? "gui" : "full", "-p", folder, "-d", String(delay)];
    if (copy)
        args.push("-c");
    return args;
}
