import QtQuick
import QtTest
import "../../../modules/assistant/assistantLook.js" as Look

TestCase {
    name: "AssistantLook"

    readonly property var theme: ({ surface: "#111111", primary: "#222222", text: "#333333", accent: "#444444" })

    function test_colours() {
        compare(Look.colours("green", theme, false).main, "#19e07a");
        compare(Look.colours("palette", theme, false), { back: "#111111", main: "#222222", light: "#333333", accent: "#444444" });
        compare(Look.colours("unknown", theme, false), Look.colours("red", theme, false));
        compare(Look.colours("red", theme, true).light, "#ffffff");
    }

    function test_figurePart() {
        compare(Look.figurePart(1000, 100), 0.55);
        compare(Look.figurePart(1000, 560), 0.4);
        compare(Look.figurePart(1000, 5000), 0.3);
        compare(Look.figurePart(0, 10), 0.55);
    }

    function test_figure() {
        compare(Look.figure("ready", "", false), "calm");
        compare(Look.figure("ready", "", true), "asleep");
        compare(Look.figure("noKey", "", false), "asleep");
        compare(Look.figure("ready", "waiting", true), "thinking");
        compare(Look.figure("ready", "writing", true), "speaking");
    }
}
