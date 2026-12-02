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
}
