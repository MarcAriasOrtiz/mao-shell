.pragma library

// Texts and controls of the media widget. Pure. A player is an entry of
// MediaService.players, or null.

// { action, icon, enabled } of the play/pause button.
function playButton(player) {
    const playing = !!player && player.state === "playing";
    return {
        action: playing ? "pause" : "play",
        icon: playing ? "pause" : "play",
        enabled: !!player && player.canControl === true && player.canTogglePlaying === true
    };
}

function canGo(player, direction) {
    return !!player && player.canControl === true && player[direction === "next" ? "canGoNext" : "canGoPrevious"] === true;
}

// The artist, or the player's name when the track has none.
function subtitle(player) {
    return player ? player.artist || player.identity || "" : "";
}

// Title and artist of a player in a list, "" when it has no track.
function trackLine(player) {
    return player ? [player.title, player.artist].filter(t => !!t).join(" · ") : "";
}

// Seconds as "3:05" or "1:02:03"; "" when unknown.
function time(seconds) {
    if (typeof seconds !== "number" || !isFinite(seconds) || seconds < 0)
        return "";
    const total = Math.floor(seconds);
    const hours = Math.floor(total / 3600);
    const minutes = Math.floor(total / 60) % 60;
    const two = n => String(n).padStart(2, "0");
    return hours > 0 ? `${hours}:${two(minutes)}:${two(total % 60)}` : `${minutes}:${two(total % 60)}`;
}

// { level, position, length } of the playback line, or null when the player
// does not report the position. Streams have no length (or an absurd one).
function progress(position, length) {
    if (time(position) === "")
        return null;
    const known = time(length) !== "" && length > 0 && length < 360000;
    const at = known ? Math.min(position, length) : position;
    return { level: known ? at / length : 0, position: time(at), length: known ? time(length) : "" };
}
