import QtQuick
import QtTest
import "../../../modules/bar/widgets/audioWidgetLogic.js" as Logic

TestCase {
    name: "AudioWidgetLogic"

    function test_icons() {
        compare(Logic.outputIcon({ volume: 0.8, muted: false }), "volume");
        compare(Logic.outputIcon({ volume: 0.2, muted: false }), "volume-low");
        compare(Logic.outputIcon({ volume: 0.8, muted: true }), "volume-muted");
        compare(Logic.outputIcon(null), "volume-muted");
        compare(Logic.inputIcon({ volume: 0.5, muted: false }), "mic");
        compare(Logic.inputIcon({ volume: 0.5, muted: true }), "mic-muted");
        compare(Logic.inputIcon({ volume: null, muted: null }), "mic-muted");
    }

    function test_percent() {
        compare(Logic.percent({ volume: 0.4 }), 40);
        compare(Logic.percent({ volume: 1.25 }), 125);
        compare(Logic.percent({ volume: null }), 0);
        compare(Logic.percent(null), 0);
    }

    function test_wheelVolume() {
        const at = v => ({ volume: v, muted: false });
        compare(Logic.wheelVolume(at(0.5), 1, 5), 0.55);
        compare(Logic.wheelVolume(at(0.5), -2, 5), 0.4);
        // Off the grid: the first notch lands on it.
        compare(Logic.wheelVolume(at(0.47), 1, 5), 0.5);
        compare(Logic.wheelVolume(at(0.47), -1, 5), 0.45);
        // Never above 100 % by the wheel, never below 0.
        compare(Logic.wheelVolume(at(0.98), 1, 5), 1);
        compare(Logic.wheelVolume(at(1), 3, 5), 1);
        compare(Logic.wheelVolume(at(0.03), -1, 5), 0);
        // Already above 100 %: kept going up, lowered from where it is.
        compare(Logic.wheelVolume(at(1.3), 1, 5), 1.3);
        compare(Logic.wheelVolume(at(1.3), -1, 5), 1.25);
        // Step limits.
        compare(Logic.wheelVolume(at(0.5), 1, 50), 0.6);
        compare(Logic.wheelVolume(at(0.5), 1, 0), 0.55);
        compare(Logic.wheelVolume(at(0.5), 0, 5), null);
        compare(Logic.wheelVolume(null, 1, 5), null);
        compare(Logic.wheelVolume({ volume: null }, 1, 5), null);
    }
}
