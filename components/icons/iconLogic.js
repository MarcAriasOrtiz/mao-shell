.pragma library

// Icon names, sizes and tones. Pure, so it can be unit tested. Every name has a
// file assets/icons/<name>.svg (24x24, white strokes, coloured at runtime).

const FALLBACK = "unknown";

const NAMES = [
    "app", "apps", "back", "battery", "battery-charging", "bell", "bell-off", "bell-unread", "bluetooth",
    "bluetooth-connected", "bluetooth-off", "brightness", "calculator", "calendar", "camera", "chart", "check",
    "chevron-down", "chevron-left", "chevron-right", "chevron-up", "clipboard", "close", "coffee",
    "assistant", "assistant-droide", "assistant-oni", "assistant-robot", "coffee-off", "command", "cpu", "dashboard", "device", "drive", "edit", "error", "ethernet", "fan", "file",
    "folder", "gamepad", "gauge", "gpu", "headphones", "humidity", "image", "info", "keyboard",
    "language", "layers", "layout", "lock", "logout", "memory", "mic", "mic-muted", "minus", "monitor", "mouse", "music",
    "network-off", "next", "palette", "pause", "phone", "play", "plus", "power", "previous", "reboot", "refresh",
    "search", "settings", "shapes", "shuffle", "sparkles", "speaker", "star", "sunrise", "sunset",
    "suspend", "temperature", "terminal", "timer", "trash", "unknown", "updates", "updates-available",
    "updates-failed", "visibility", "volume", "volume-low", "volume-muted", "vpn", "warning",
    "weather-clear", "weather-clear-night", "weather-cloudy", "weather-drizzle", "weather-fog",
    "weather-partly", "weather-partly-night", "weather-rain", "weather-snow", "weather-storm", "wellbeing", "wifi",
    "wifi-off", "wind", "windows"
];

// Theme token of each tone. All of them but `surface` and `disabled` have guaranteed contrast on `surface`.
const TONES = {
    normal: "text",
    muted: "textMuted",
    // Only on top of a `primary` fill.
    surface: "surface",
    disabled: "textDisabled",
    primary: "primary",
    accent: "accent",
    // The icons of the bars: the colour chosen in Settings → Icons (icons.barColor).
    bar: "barIcon",
    success: "success",
    warning: "warning",
    error: "error"
};

// Pixel size, relative to the text size so icons follow text scaling.
const SIZES = { sm: 1.15, normal: 1.4, md: 1.7, lg: 2, xl: 3 };

function isName(name) {
    return NAMES.includes(name);
}

function toneToken(tone) {
    return Object.prototype.hasOwnProperty.call(TONES, tone) ? TONES[tone] : TONES.normal;
}

function pixelSize(size, textSize) {
    const factor = Object.prototype.hasOwnProperty.call(SIZES, size) ? SIZES[size] : SIZES.normal;
    return Math.round(textSize * factor);
}
