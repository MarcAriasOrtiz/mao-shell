.pragma library

// Pure logic of TimerService (P5-022): durations, remaining and elapsed time
// measured from the system clock, display text and the commands run when the
// timer ends. Times are in milliseconds since the epoch unless named seconds.

// Longest timer: 23:59:59.
const MAX_SECONDS = 24 * 3600 - 1;

// Quick choices in the panel, in seconds.
const PRESETS = [60, 300, 600, 1500];

// The freedesktop sound theme's alarm.
const SOUND_FILE = "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga";

// A duration in whole seconds within 0..MAX_SECONDS; 0 for anything else.
function clampSeconds(value) {
    const n = Math.round(Number(value));
    if (!Number.isFinite(n) || n <= 0)
        return 0;
    return Math.min(MAX_SECONDS, n);
}

// Seconds left of a running timer that ends at `endAt`, rounded up so the
// display reaches 0 when it ends, never below 0.
function secondsLeft(endAt, now) {
    return Math.max(0, Math.ceil((endAt - now) / 1000));
}

// Milliseconds a stopwatch shows: what it had when it was paused plus the
// time since it started again.
function elapsed(accumulated, startedAt, running, now) {
    return accumulated + (running ? Math.max(0, now - startedAt) : 0);
}

function pad(n) {
    return n < 10 ? `0${n}` : `${n}`;
}

// "mm:ss", or "h:mm:ss" from one hour.
function format(seconds) {
    const s = Math.max(0, Math.floor(Number(seconds) || 0));
    const h = Math.floor(s / 3600);
    const m = Math.floor((s % 3600) / 60);
    return h > 0 ? `${h}:${pad(m)}:${pad(s % 60)}` : `${pad(m)}:${pad(s % 60)}`;
}

// Minutes and seconds of a duration, for the panel's fields.
function split(seconds) {
    const s = clampSeconds(seconds);
    return { minutes: Math.floor(s / 60), seconds: s % 60 };
}

// notify-send arguments of the end of a timer. Text comes translated.
function notifyCommand(title, body) {
    return ["notify-send", "--app-name=mao-shell", "--urgency=normal", "--icon=alarm-symbolic",
        "--", String(title), String(body)];
}

function soundCommand(file) {
    return ["pw-play", "--", String(file)];
}
