pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick
import "mediaLogic.js" as Logic

// Media players through MPRIS (COMPONENT_SPECS.md §13), with no per-player
// code. Event-driven through Quickshell.Services.Mpris; nothing is polled.
//
//   - players: [{ id, identity, desktopEntry, title, artist, album, artUrl,
//     state ("playing", "paused", "stopped"), lengthSeconds, canControl,
//     canPlay, canPause, canTogglePlaying, canGoNext, canGoPrevious,
//     canRaise, canSeek }].
//     id is the player's D-Bus name. playerctld, which re-exports another
//     player, is left out. artUrl is a file:// or http(s) URL, else "".
//   - active / activeId: the player shown by default. Rule: among playing
//     players the most recently active one, else the most recently active
//     of all. A player becomes "recently active" when it appears, changes
//     playback state or changes track.
//   - select(id): the user's choice of active player. It holds until that player
//     goes away or another one starts playing; select("") returns to the rule.
//   - position(id): seconds played, or null. MPRIS does not announce it as it
//     advances, so whoever shows it reads it again while it is visible.
//   - seek(id, seconds): jumps inside the track, kept to its length.
//   - Requests: play, pause, togglePlaying, next, previous and raise (shows the
//     application), for a player id
//     ("" means the active player). They are sent only when the player
//     advertises the capability, and return true when sent; the state above
//     changes only when the player reports it.
//
// Status is "ready": MPRIS needs only the session bus, and no players is a
// normal state.
//
// IPC: `qs ipc call media snapshot` (JSON) and
// `play|pause|togglePlaying|next|previous|raise|select|position <id or "">`,
// `seek <id or ""> <seconds>`.
Singleton {
    id: root

    readonly property string status: "ready"
    readonly property string errorString: ""

    // Every player except playerctld's proxy. Mpris.players is an
    // UntypedObjectModel, opaque to the linter.
    // qmllint disable missing-property
    readonly property var sources: Mpris.players.values.filter(p => !Logic.isProxy(p.dbusName))
    // qmllint enable missing-property
    readonly property var players: root.sources.map(p => d.summary(p))
    readonly property string activeId: Logic.selectActive(root.players, d.activity, d.selected)
    readonly property var active: root.players.find(p => p.id === root.activeId) ?? null

    function play(id: string): bool {
        return d.request("play", id);
    }

    function pause(id: string): bool {
        return d.request("pause", id);
    }

    function togglePlaying(id: string): bool {
        return d.request("togglePlaying", id);
    }

    function next(id: string): bool {
        return d.request("next", id);
    }

    function previous(id: string): bool {
        return d.request("previous", id);
    }

    function position(id: string): var {
        const target = id === "" ? root.activeId : id;
        const player = root.sources.find(p => p.dbusName === target) ?? null;
        return player !== null && player.positionSupported ? player.position : null;
    }

    function seek(id: string, seconds: real): bool {
        const target = id === "" ? root.activeId : id;
        const player = root.sources.find(p => p.dbusName === target) ?? null;
        const summary = player === null ? null : d.summary(player);
        const at = Logic.clampPosition(seconds, summary?.lengthSeconds);
        if (at === null || !Logic.canRequest(summary, "seek")) {
            console.info(log, `seek: refused for ${target || "no player"}`);
            return false;
        }
        player.position = at;
        console.debug(log, `seek request to ${target}`);
        return true;
    }

    function raise(id: string): bool {
        return d.request("raise", id);
    }

    function select(id: string): bool {
        if (id !== "" && !root.sources.some(p => p.dbusName === id)) {
            console.warn(log, `select: no player "${id}"`);
            return false;
        }
        d.selected = id;
        return true;
    }

    QtObject {
        id: d

        property string selected: ""

        // Player id -> activity counter (Logic.selectActive).
        property var activity: ({})
        property int counter: 0

        function touch(id: string) {
            d.counter++;
            const next = Object.assign({}, d.activity);
            next[id] = d.counter;
            d.activity = next;
        }

        function forget(id: string) {
            if (d.selected === id)
                d.selected = "";
            if (!(id in d.activity))
                return;
            const next = Object.assign({}, d.activity);
            delete next[id];
            d.activity = next;
        }

        function summary(p: MprisPlayer): var {
            return {
                id: p.dbusName,
                identity: p.identity,
                desktopEntry: p.desktopEntry,
                title: p.trackTitle,
                artist: p.trackArtist,
                album: p.trackAlbum,
                artUrl: Logic.safeArtUrl(p.trackArtUrl),
                state: Logic.stateName(p.playbackState),
                lengthSeconds: p.lengthSupported ? Math.round(p.length) : null,
                canControl: p.canControl,
                canPlay: p.canPlay,
                canPause: p.canPause,
                canTogglePlaying: p.canTogglePlaying,
                canGoNext: p.canGoNext,
                canGoPrevious: p.canGoPrevious,
                canRaise: p.canRaise,
                canSeek: p.canSeek && p.positionSupported
            };
        }

        function request(action: string, id: string): bool {
            const target = id === "" ? root.activeId : id;
            const player = root.sources.find(p => p.dbusName === target) ?? null;
            if (player === null) {
                console.warn(log, `${action}: ${target === "" ? "no player" : `no player "${target}"`}`);
                return false;
            }
            if (!Logic.canRequest(d.summary(player), action)) {
                console.info(log, `${action}: not supported by ${target}`);
                return false;
            }
            if (action === "play")
                player.play();
            else if (action === "pause")
                player.pause();
            else if (action === "togglePlaying")
                player.togglePlaying();
            else if (action === "next")
                player.next();
            else if (action === "raise")
                player.raise();
            else
                player.previous();
            console.debug(log, `${action} request to ${target}`);
            return true;
        }
    }

    // Tracks activity per player for the active-player rule. The model is the
    // ObjectModel itself, so existing delegates survive when players come and
    // go (a filtered array would recreate them all and reset the order).
    Instantiator {
        model: Mpris.players

        delegate: Connections {
            id: watcher

            required property MprisPlayer modelData
            readonly property string playerId: watcher.modelData.dbusName
            readonly property bool proxy: Logic.isProxy(watcher.playerId)

            target: watcher.proxy ? null : watcher.modelData

            function onPlaybackStateChanged() {
                d.touch(watcher.playerId);
                if (watcher.modelData.playbackState === MprisPlaybackState.Playing && d.selected !== watcher.playerId)
                    d.selected = "";
            }

            function onPostTrackChanged() {
                d.touch(watcher.playerId);
            }

            Component.onCompleted: {
                if (watcher.proxy)
                    return;
                d.touch(watcher.playerId);
                console.info(log, `player added: ${watcher.playerId}`);
            }
            Component.onDestruction: {
                if (watcher.proxy)
                    return;
                d.forget(watcher.playerId);
                console.info(log, `player removed: ${watcher.playerId}`);
            }
        }
    }

    onActiveIdChanged: console.debug(log, `active player: ${root.activeId || "none"}`)

    LoggingCategory {
        id: log
        name: "mao.services.media"
        defaultLogLevel: LoggingCategory.Info
    }

    IpcHandler {
        target: "media"

        function snapshot(): string {
            return JSON.stringify({ status: root.status, activeId: root.activeId, players: root.players });
        }

        function play(id: string): string {
            return root.play(id) ? "ok" : "error: request refused";
        }

        function pause(id: string): string {
            return root.pause(id) ? "ok" : "error: request refused";
        }

        function togglePlaying(id: string): string {
            return root.togglePlaying(id) ? "ok" : "error: request refused";
        }

        function next(id: string): string {
            return root.next(id) ? "ok" : "error: request refused";
        }

        function previous(id: string): string {
            return root.previous(id) ? "ok" : "error: request refused";
        }

        function position(id: string): string {
            return JSON.stringify(root.position(id));
        }

        function seek(id: string, seconds: string): string {
            const value = /^\d+(\.\d+)?$/.test(seconds) ? Number(seconds) : NaN;
            return root.seek(id, value) ? "ok" : "error: request refused";
        }

        function raise(id: string): string {
            return root.raise(id) ? "ok" : "error: request refused";
        }

        function select(id: string): string {
            return root.select(id) ? "ok" : "error: request refused";
        }
    }
}
