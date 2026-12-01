import QtQuick
import QtTest
import "../../../services/audio/audioLogic.js" as Logic

TestCase {
    name: "AudioLogic"

    function node(fields) {
        return Object.assign({ id: 42, name: "alsa_output.pci", description: "Audio Interno", nickname: "", isSink: true, isStream: false, hasAudio: true, ready: true, volume: 0.4, muted: false }, fields);
    }

    function test_kinds() {
        verify(Logic.isKind("sink"));
        verify(Logic.isKind("source"));
        verify(!Logic.isKind("Sink"));
        verify(!Logic.isKind(""));
        verify(!Logic.isKind(undefined));
    }

    function test_clampVolume() {
        compare(Logic.clampVolume(0.5, 1), 0.5);
        compare(Logic.clampVolume(1.7, 1), 1);
        compare(Logic.clampVolume(-0.2, 1), 0);
        compare(Logic.clampVolume(0.30000001, 1), 0.3);
        compare(Logic.clampVolume(NaN, 1), null);
        compare(Logic.clampVolume(Infinity, 1), null);
        compare(Logic.clampVolume("0.5", 1), null);
        compare(Logic.clampVolume(null, 1), null);
        // An invalid limit falls back to 100 %.
        compare(Logic.clampVolume(2, 0), 1);
    }

    function test_parseVolume() {
        compare(Logic.parseVolume("0.4", 0.9, 1), 0.4);
        compare(Logic.parseVolume("40%", 0.9, 1), 0.4);
        compare(Logic.parseVolume(" 40 % ", 0.9, 1), 0.4);
        compare(Logic.parseVolume("+5%", 0.4, 1), 0.45);
        compare(Logic.parseVolume("-5%", 0.4, 1), 0.35);
        compare(Logic.parseVolume("+0.1", 0.4, 1), 0.5);
        compare(Logic.parseVolume("+50%", 0.8, 1), 1);
        compare(Logic.parseVolume("-50%", 0.2, 1), 0);
        compare(Logic.parseVolume("150%", 0.2, 1), 1);
        // A relative change needs a current volume.
        compare(Logic.parseVolume("+5%", null, 1), null);
        compare(Logic.parseVolume("", 0.4, 1), null);
        compare(Logic.parseVolume("abc", 0.4, 1), null);
        compare(Logic.parseVolume("5%%", 0.4, 1), null);
        compare(Logic.parseVolume("1e3", 0.4, 1), null);
        compare(Logic.parseVolume(undefined, 0.4, 1), null);
    }

    function test_parseBool() {
        compare(Logic.parseBool("true"), true);
        compare(Logic.parseBool("TRUE"), true);
        compare(Logic.parseBool("1"), true);
        compare(Logic.parseBool("false"), false);
        compare(Logic.parseBool("0"), false);
        compare(Logic.parseBool("yes"), null);
        compare(Logic.parseBool(""), null);
    }

    function test_displayName() {
        compare(Logic.displayName(node({})), "Audio Interno");
        compare(Logic.displayName(node({ description: "", nickname: "Interno" })), "Interno");
        compare(Logic.displayName(node({ description: "", nickname: "" })), "alsa_output.pci");
        compare(Logic.displayName(null), "");
    }

    function test_isDevice() {
        verify(Logic.isDevice(node({}), "sink"));
        verify(!Logic.isDevice(node({}), "source"));
        verify(Logic.isDevice(node({ isSink: false }), "source"));
        // Application streams and nodes without audio are not devices.
        verify(!Logic.isDevice(node({ isStream: true }), "sink"));
        verify(!Logic.isDevice(node({ hasAudio: false }), "sink"));
        verify(!Logic.isDevice(null, "sink"));
    }

    function test_summary() {
        compare(Logic.summary(node({})), { id: 42, name: "alsa_output.pci", description: "Audio Interno", volume: 0.4, muted: false });
        compare(Logic.summary(node({ volume: 0.123456, muted: true })).volume, 0.123);
        compare(Logic.summary(node({ muted: true })).muted, true);
        // Louder than 100 % (set by another tool) is reported as it is.
        compare(Logic.summary(node({ volume: 1.5 })).volume, 1.5);
        // Not bound yet: volume and mute are unknown.
        const unbound = Logic.summary(node({ ready: false }));
        compare(unbound.volume, null);
        compare(unbound.muted, null);
        compare(Logic.summary(node({ volume: NaN })).volume, null);
        compare(Logic.summary(null), null);
    }

    function test_status() {
        compare(Logic.status(true, false, false), "ready");
        compare(Logic.status(true, true, true), "ready");
        compare(Logic.status(false, false, false), "initializing");
        compare(Logic.status(false, false, true), "unavailable");
        // Connection lost after being connected.
        compare(Logic.status(false, true, false), "unavailable");
    }
}
