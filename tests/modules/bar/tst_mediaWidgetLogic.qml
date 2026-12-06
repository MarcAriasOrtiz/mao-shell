import QtQuick
import QtTest
import "../../../modules/bar/widgets/mediaWidgetLogic.js" as Logic

TestCase {
    name: "MediaWidgetLogic"

    readonly property var player: ({ state: "playing", canControl: true, canPause: true, canPlay: true, canTogglePlaying: true, canGoNext: true, canGoPrevious: false, title: "T", artist: "", identity: "App" })

    function with_(fields) {
        return Object.assign({}, player, fields);
    }

    function test_playButton() {
        compare(Logic.playButton(player), { action: "pause", icon: "pause", enabled: true });
        compare(Logic.playButton(with_({ state: "paused" })).icon, "play");
        compare(Logic.playButton(with_({ state: "stopped", canTogglePlaying: false, canPlay: false })).enabled, false);
        compare(Logic.playButton(with_({ canControl: false })).enabled, false);
        compare(Logic.playButton(null).enabled, false);
    }

    function test_canGo() {
        verify(Logic.canGo(player, "next"));
        verify(!Logic.canGo(player, "previous"));
        verify(!Logic.canGo(with_({ canControl: false }), "next"));
        verify(!Logic.canGo(null, "next"));
    }

    function test_time() {
        compare(Logic.time(0), "0:00");
        compare(Logic.time(185.9), "3:05");
        compare(Logic.time(3723), "1:02:03");
        compare(Logic.time(-1), "");
        compare(Logic.time(null), "");
    }

    function test_progress() {
        compare(Logic.progress(45, 180), { level: 0.25, position: "0:45", length: "3:00" });
        compare(Logic.progress(200, 180).position, "3:00");
        compare(Logic.progress(45, null), { level: 0, position: "0:45", length: "" });
        compare(Logic.progress(45, 9e12).length, "");
        compare(Logic.progress(45, 0).length, "");
        compare(Logic.progress(null, 180), null);
    }

    function test_texts() {
        compare(Logic.subtitle(player), "App");
        compare(Logic.subtitle(with_({ artist: "A" })), "A");
        compare(Logic.trackLine(with_({ artist: "A" })), "T · A");
        compare(Logic.trackLine(with_({ title: "" })), "");
    }
}
