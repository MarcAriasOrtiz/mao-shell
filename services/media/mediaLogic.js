.pragma library

// Pure helpers for MediaService (COMPONENT_SPECS.md §13). Players are passed
// as plain objects, so everything here can be unit tested without D-Bus.

// MprisPlaybackState values (Quickshell.Services.Mpris): Stopped, Playing, Paused.
const STATES = ["stopped", "playing", "paused"];

// Control requests and the capability each one needs.
const ACTIONS = {
    play: "canPlay",
    pause: "canPause",
    togglePlaying: "canTogglePlaying",
    next: "canGoNext",
    previous: "canGoPrevious",
    raise: "canRaise",
    seek: "canSeek"
};

function stateName(value) {
    return STATES[value] ?? "stopped";
}

function isAction(action) {
    return Object.prototype.hasOwnProperty.call(ACTIONS, action);
}

// playerctld re-exports the player it considers active under its own name;
// listing it too would show every track twice.
function isProxy(dbusName) {
    return /^org\.mpris\.MediaPlayer2\.playerctld(\.|$)/.test(String(dbusName ?? ""));
}

// Art URLs the UI may load: local files and http(s). Anything else is "".
function safeArtUrl(url) {
    const text = String(url ?? "").trim();
    return /^(file:\/\/\/|https?:\/\/)\S+$/i.test(text) && text.length <= 4096 ? text : "";
}

// Whether a player (plain object) supports a control action. Everything
// needs canControl, except raise, which belongs to the application.
function canRequest(player, action) {
    return !!player && isAction(action) && (action === "raise" || player.canControl === true) && player[ACTIONS[action]] === true;
}

// A seek request in seconds kept inside the track; null when it is not a
// finite number. `length` is null when unknown.
function clampPosition(seconds, length) {
    if (typeof seconds !== "number" || !isFinite(seconds))
        return null;
    const at = Math.max(0, seconds);
    return typeof length === "number" && length > 0 ? Math.min(at, length) : at;
}

// The active player's id: the one the user selected while it exists; else,
// among playing players the most recently active, else the most recently
// active of all; "" with no players.
// `activity` maps id -> a counter that grows each time a player appears,
// changes playback state or changes track.
function selectActive(players, activity, selected) {
    const list = Array.isArray(players) ? players : [];
    if (selected && list.some(p => p.id === selected))
        return selected;
    const recent = (a, b) => (activity?.[b.id] ?? 0) - (activity?.[a.id] ?? 0);
    const playing = list.filter(p => p.state === "playing").sort(recent);
    if (playing.length > 0)
        return playing[0].id;
    const all = list.slice().sort(recent);
    return all.length > 0 ? all[0].id : "";
}
