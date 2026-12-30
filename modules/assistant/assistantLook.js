.pragma library

// Colours of the assistant's screen (P6-002), always dark: { back, main,
// light, accent }. `palette` is the theme's { surface, primary, text, accent }.

const LOOKS = {
    red: { back: "#0a0306", main: "#ff3348", light: "#ffd9d2", accent: "#28f0ff" },
    pink: { back: "#08060a", main: "#ff3fa4", light: "#f4f1f6", accent: "#ffffff" },
    green: { back: "#030806", main: "#19e07a", light: "#d8ffe9", accent: "#ffffff" }
};

function colours(name, palette, highContrast) {
    const c = name === "palette" ? { back: palette.surface, main: palette.primary, light: palette.text, accent: palette.accent }
        : LOOKS[name] ?? LOOKS.red;
    return highContrast ? { back: "#000000", main: c.main, light: "#ffffff", accent: c.accent } : c;
}

// The part of the panel's height left to the mascot when the conversation takes
// `taken` px: between 0.3 and 0.55, in steps so it does not move with each line.
function figurePart(height, taken) {
    return height <= 0 ? 0.55 : Math.max(0.3, Math.min(0.55, Math.floor((1 - taken / height) * 20) / 20));
}

// What the mascot does. `status` and `phase` are AssistantService's.
function figure(status, phase, quiet) {
    if (phase === "waiting" || phase === "thinking")
        return "thinking";
    if (phase === "writing")
        return "speaking";
    return quiet || status !== "ready" ? "asleep" : "calm";
}
