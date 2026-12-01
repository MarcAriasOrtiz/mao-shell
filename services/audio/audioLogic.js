.pragma library

// Pure helpers for AudioService (COMPONENT_SPECS.md §11). Nodes are passed as
// plain objects, so everything here can be unit tested without PipeWire.

// Device kinds: "sink" (output) and "source" (input).
const KINDS = ["sink", "source"];

// Highest volume a request may set (1.0 = 100 %). Louder levels set by other
// tools are still reported as they are.
const MAX_VOLUME = 1.0;

function isKind(kind) {
    return KINDS.includes(kind);
}

// A volume request clamped to 0..max, rounded to 0.001; null when it is not a
// finite number.
function clampVolume(value, max) {
    const limit = Number.isFinite(max) && max > 0 ? max : MAX_VOLUME;
    if (typeof value !== "number" || !Number.isFinite(value))
        return null;
    return round3(Math.min(limit, Math.max(0, value)));
}

// Volume text from IPC: "0.4", "40%", "+5%" or "-5%" (relative to current).
// Returns the clamped new volume, or null when the text is invalid or a
// relative change has no current volume.
function parseVolume(text, current, max) {
    const match = /^\s*([+-]?)(\d+(?:\.\d+)?)\s*(%?)\s*$/.exec(String(text ?? ""));
    if (!match)
        return null;
    const amount = Number(match[2]) / (match[3] === "%" ? 100 : 1);
    if (match[1] === "")
        return clampVolume(amount, max);
    if (typeof current !== "number" || !Number.isFinite(current))
        return null;
    return clampVolume(current + (match[1] === "+" ? amount : -amount), max);
}

// "true"/"false"/"1"/"0" from IPC as a boolean, or null.
function parseBool(text) {
    const value = String(text ?? "").trim().toLowerCase();
    if (value === "true" || value === "1")
        return true;
    if (value === "false" || value === "0")
        return false;
    return null;
}

// The name shown for a node: description, else nickname, else node name.
function displayName(node) {
    if (!node)
        return "";
    return node.description || node.nickname || node.name || "";
}

// A hardware or virtual audio device of the given kind (not an application
// stream). `node` is { isSink, isStream, hasAudio }.
function isDevice(node, kind) {
    if (!node || !node.hasAudio || node.isStream)
        return false;
    return kind === "sink" ? node.isSink === true : node.isSink === false;
}

// Plain state of a default device: { id, name, description, volume, muted },
// or null. Volume and mute are null until the node is bound (`ready`).
function summary(node) {
    if (!node)
        return null;
    const ready = node.ready === true && node.hasAudio === true;
    return {
        id: node.id,
        name: node.name || "",
        description: displayName(node),
        volume: ready && Number.isFinite(node.volume) ? round3(node.volume) : null,
        muted: ready ? node.muted === true : null
    };
}

// Service status: "ready" when connected; "initializing" until the first
// connection or the grace period ends; "unavailable" otherwise (PipeWire
// missing, or the connection was lost).
function status(ready, everReady, graceOver) {
    if (ready)
        return "ready";
    return everReady || graceOver ? "unavailable" : "initializing";
}

function round3(value) {
    return Math.round(value * 1000) / 1000;
}
