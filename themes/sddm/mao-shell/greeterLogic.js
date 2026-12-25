.pragma library

// Pure logic of the login screen: the checked values of theme.conf, texts and
// the frame's shape. theme.conf.user is written without root, so nothing in
// it is trusted: an invalid value gives the default.

const TEXTS = {
    es: {
        password: "Contraseña", wrong: "Contraseña incorrecta", capsLock: "Bloq Mayús activado", checking: "Comprobando…",
        session: "Sesión", user: "Usuario", layout: "Teclado", suspend: "Suspender", reboot: "Reiniciar", powerOff: "Apagar",
        login: "Entrar", morning: "Buenos días", afternoon: "Buenas tardes", evening: "Buenas noches", dateFormat: "d 'de' MMMM"
    },
    en: {
        password: "Password", wrong: "Wrong password", capsLock: "Caps Lock is on", checking: "Checking…",
        session: "Session", user: "User", layout: "Keyboard", suspend: "Suspend", reboot: "Restart", powerOff: "Shut down",
        login: "Log in", morning: "Good morning", afternoon: "Good afternoon", evening: "Good evening", dateFormat: "MMMM d"
    }
};

function language(value, locale) {
    const wanted = String(value || locale || "").slice(0, 2).toLowerCase();
    return Object.prototype.hasOwnProperty.call(TEXTS, wanted) ? wanted : "en";
}

function colour(value, fallback) {
    return /^#[0-9A-Fa-f]{6}$/.test(String(value ?? "")) ? String(value) : fallback;
}

function number(value, min, max, fallback) {
    const n = value === "" || value === null || value === undefined ? NaN : Number(value);
    return isFinite(n) ? Math.max(min, Math.min(max, n)) : fallback;
}

function flag(value, fallback) {
    const text = String(value ?? "").toLowerCase();
    return text === "true" ? true : text === "false" ? false : fallback;
}

// Only absolute paths of local files.
function fileUrl(value) {
    const path = String(value ?? "");
    return path.startsWith("/") && !path.includes("\n") ? `file://${path.split("/").map(encodeURIComponent).join("/")}` : "";
}

function greeting(hour) {
    return hour >= 6 && hour < 13 ? "morning" : hour >= 13 && hour < 21 ? "afternoon" : "evening";
}

function capitalized(text) {
    return text.charAt(0).toLocaleUpperCase() + text.slice(1);
}

// "Hyprland (uwsm-managed)" and the like are left as they are; a session's
// name without control characters.
function label(text) {
    return String(text ?? "").replace(/[\s\u0000-\u001f\u007f]+/g, " ").trim();
}

function next(index, count) {
    return count > 0 ? (index + 1) % count : 0;
}

// The frame: the screen minus a hole with rounded corners, as an SVG path
// (odd-even fill).
function framePath(width, height, hole, radius) {
    const r = Math.max(0, Math.min(radius, hole.width / 2, hole.height / 2));
    const x = hole.x, y = hole.y, right = x + hole.width, bottom = y + hole.height;
    return `M0,0 H${width} V${height} H0 Z `
        + `M${x + r},${y} H${right - r} A${r},${r} 0 0 1 ${right},${y + r} V${bottom - r} A${r},${r} 0 0 1 ${right - r},${bottom} `
        + `H${x + r} A${r},${r} 0 0 1 ${x},${bottom - r} V${y + r} A${r},${r} 0 0 1 ${x + r},${y} Z`;
}
