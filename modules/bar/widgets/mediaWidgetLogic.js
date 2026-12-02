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
