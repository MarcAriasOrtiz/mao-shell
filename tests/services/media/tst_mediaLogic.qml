import QtQuick
import QtTest
import "../../../services/media/mediaLogic.js" as Logic

TestCase {
    name: "MediaLogic"

    function player(fields) {
        return Object.assign({ id: "org.mpris.MediaPlayer2.spotify", state: "paused", canControl: true, canPlay: true, canPause: true, canTogglePlaying: true, canGoNext: true, canGoPrevious: true }, fields);
    }

    function test_stateName() {
        compare(Logic.stateName(0), "stopped");
        compare(Logic.stateName(1), "playing");
        compare(Logic.stateName(2), "paused");
        compare(Logic.stateName(7), "stopped");
        compare(Logic.stateName(undefined), "stopped");
    }

    function test_isProxy() {
        verify(Logic.isProxy("org.mpris.MediaPlayer2.playerctld"));
        verify(Logic.isProxy("org.mpris.MediaPlayer2.playerctld.instance123"));
        verify(!Logic.isProxy("org.mpris.MediaPlayer2.spotify"));
        verify(!Logic.isProxy("org.mpris.MediaPlayer2.playerctldx"));
        verify(!Logic.isProxy(undefined));
    }

    function test_safeArtUrl() {
        compare(Logic.safeArtUrl("https://i.scdn.co/image/ab67"), "https://i.scdn.co/image/ab67");
        compare(Logic.safeArtUrl("http://example.org/a.png"), "http://example.org/a.png");
        compare(Logic.safeArtUrl("file:///home/mao/.cache/art.png"), "file:///home/mao/.cache/art.png");
        compare(Logic.safeArtUrl(" file:///tmp/a.png "), "file:///tmp/a.png");
        compare(Logic.safeArtUrl("javascript:alert(1)"), "");
        compare(Logic.safeArtUrl("data:image/png;base64,AAAA"), "");
        compare(Logic.safeArtUrl("file://host/a.png"), "");
        compare(Logic.safeArtUrl("https://a b"), "");
        compare(Logic.safeArtUrl("https://" + "a".repeat(5000)), "");
        compare(Logic.safeArtUrl(""), "");
        compare(Logic.safeArtUrl(null), "");
    }

    function test_canRequest() {
        verify(Logic.canRequest(player({}), "play"));
        verify(Logic.canRequest(player({}), "next"));
        verify(!Logic.canRequest(player({ canGoNext: false }), "next"));
        verify(Logic.canRequest(player({ canGoNext: false }), "previous"));
        // Nothing is allowed without canControl.
        verify(!Logic.canRequest(player({ canControl: false }), "pause"));
        verify(Logic.canRequest(player({ canControl: false, canRaise: true }), "raise"));
        verify(!Logic.canRequest(player({}), "raise"));
        verify(!Logic.canRequest(player({}), "quit"));
        verify(!Logic.canRequest(player({}), "toString"));
        verify(!Logic.canRequest(null, "play"));
    }

    function test_seek() {
        verify(Logic.canRequest(player({ canSeek: true }), "seek"));
        verify(!Logic.canRequest(player({}), "seek"));
        compare(Logic.clampPosition(30, 180), 30);
        compare(Logic.clampPosition(-3, 180), 0);
        compare(Logic.clampPosition(500, 180), 180);
        compare(Logic.clampPosition(500, null), 500);
        compare(Logic.clampPosition(NaN, 180), null);
        compare(Logic.clampPosition("5", 180), null);
    }

    function test_selectActive() {
        const a = player({ id: "a", state: "paused" });
        const b = player({ id: "b", state: "playing" });
        const c = player({ id: "c", state: "playing" });
        // The user's selection wins while that player exists.
        compare(Logic.selectActive([a, b], { a: 5, b: 1 }, "a"), "a");
        compare(Logic.selectActive([a, b], { a: 5, b: 1 }, "gone"), "b");
        compare(Logic.selectActive([a, b], { a: 5, b: 1 }, ""), "b");
        // Playing wins over more recent paused players.
        compare(Logic.selectActive([a, b], { a: 5, b: 1 }), "b");
        // Among playing players, the most recent.
        compare(Logic.selectActive([a, b, c], { a: 9, b: 2, c: 3 }), "c");
        compare(Logic.selectActive([a, b, c], { a: 9, b: 4, c: 3 }), "b");
        // None playing: the most recent of all.
        const d = player({ id: "d", state: "stopped" });
        compare(Logic.selectActive([a, d], { a: 1, d: 2 }), "d");
        // Unknown activity counts as oldest.
        compare(Logic.selectActive([a, d], { a: 1 }), "a");
        compare(Logic.selectActive([], {}), "");
        compare(Logic.selectActive(null, null), "");
    }
}
