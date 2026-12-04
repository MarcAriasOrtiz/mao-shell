.pragma library

// Pure logic of the user's icon overrides (IconService).

const MAX_CHARS = 262144;

// "volume.svg" -> "volume", or "" for anything else.
function nameOf(fileName) {
    const match = /^([a-z][a-z0-9-]*)\.svg$/.exec(String(fileName));
    return match ? match[1] : "";
}

// "" when the text can be used as an icon, otherwise the reason. Icons are
// drawings only: scripts and references to other files are refused.
function problem(text) {
    const s = String(text ?? "");
    if (s.length > MAX_CHARS)
        return `larger than ${MAX_CHARS} characters`;
    if (!/<svg[\s>]/i.test(s))
        return "not an SVG file";
    if (/<script|<!ENTITY|<!DOCTYPE[^>]*\[/i.test(s))
        return "contains scripts or entities";
    if (/(?:href|src)\s*=\s*["']\s*(?!#)/i.test(s) || /url\(\s*["']?(?!#|["']?#)/i.test(s))
        return "refers to other files";
    return "";
}

// Whether the user's icon is shown instead of the base one.
function usesCustom(name, available, enabled, baseNames) {
    return enabled === true && available === true && !(Array.isArray(baseNames) && baseNames.includes(name));
}

// The file to import: an absolute path or one starting with ~/, without
// control characters, ending in .svg. "" when not usable.
function importPath(path, home) {
    let p = String(path ?? "").trim();
    if (p.startsWith("~/") && String(home ?? "").startsWith("/"))
        p = String(home).replace(/\/+$/, "") + p.slice(1);
    // eslint-disable-next-line no-control-regex
    if (!p.startsWith("/") || /[\u0000-\u001f]/.test(p) || !/\.svg$/i.test(p) || p.length > 4096)
        return "";
    return p;
}

// Translation key of a problem() reason.
function problemKey(problem) {
    if (problem.startsWith("larger"))
        return "settings.icons.error.large";
    if (problem === "not an SVG file")
        return "settings.icons.error.notSvg";
    return problem === "contains scripts or entities" ? "settings.icons.error.script" : "settings.icons.error.external";
}
