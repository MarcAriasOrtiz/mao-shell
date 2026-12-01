import QtQuick
import QtTest
import "../../../modules/bar/widgets/clockLogic.js" as Logic

TestCase {
    name: "ClockLogic"

    function test_validFormats() {
        compare(Logic.validateFormat("HH:mm"), { format: "HH:mm", error: "" });
        compare(Logic.validateFormat("h:mm AP").format, "h:mm AP");
        compare(Logic.validateFormat("ddd d/M HH:mm:ss").format, "ddd d/M HH:mm:ss");
    }

    function test_invalidFormatsFallBack() {
        for (const bad of [undefined, 24, "", "HH:mm'<b>x</b>'", "yyyy-MM-dd", "HH:mm:ss HH:mm:ss HH:mm:ss HH:mm:ss"]) {
            const out = Logic.validateFormat(bad);
            compare(out.format, Logic.DEFAULT_FORMAT, `format ${bad}`);
            verify(out.error !== "", `error for ${bad}`);
        }
    }

    function test_showsSeconds() {
        verify(Logic.showsSeconds("HH:mm:ss"));
        verify(!Logic.showsSeconds("HH:mm"));
    }

    function test_verticalText() {
        compare(Logic.verticalText("13:45"), "13\n45");
        compare(Logic.verticalText("1:05 PM"), "1\n05\nPM");
        compare(Logic.verticalText("09:30:15"), "09\n30\n15");
    }

    function test_defaultFormatIsValid() {
        compare(Logic.validateFormat(Logic.DEFAULT_FORMAT).error, "");
    }
}
