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

    function test_monthGrid() {
        // December 2026 starts on a Tuesday.
        const weeks = Logic.monthGrid(2026, 11, 1, { year: 2026, month: 11, day: 4 });
        compare(weeks.length, 6);
        compare(weeks[0].length, 7);
        compare(weeks[0][0].day, 30);
        compare(weeks[0][0].inMonth, false);
        compare(weeks[0][1].day, 1);
        compare(weeks[0][1].inMonth, true);
        compare(weeks[0][4].today, true);
        compare(weeks[0][4].day, 4);
        compare(weeks[4][3].day, 31);
        compare(weeks[5][6].day, 10);
        compare(weeks[5][6].month, 0);
        compare(weeks[5][6].year, 2027);
        // Sunday first.
        const sunday = Logic.monthGrid(2026, 11, 0, null);
        compare(sunday[0][0].day, 29);
        compare(sunday[0][2].day, 1);
        compare(Logic.monthGrid(2026, 11, 7, null)[0][2].day, 1);
        // A month that starts on the first weekday.
        compare(Logic.monthGrid(2026, 5, 1, null)[0][0].day, 1);
    }

    function test_addMonths() {
        compare(Logic.addMonths(2026, 11, 1), { year: 2027, month: 0 });
        compare(Logic.addMonths(2026, 0, -1), { year: 2025, month: 11 });
        compare(Logic.addMonths(2026, 5, -18), { year: 2024, month: 11 });
    }

    function test_weekdays() {
        compare(Logic.weekdays(1), [1, 2, 3, 4, 5, 6, 0]);
        compare(Logic.weekdays(0), [0, 1, 2, 3, 4, 5, 6]);
    }

    function test_parseDate() {
        compare(Logic.parseDate("2026-12-05").getDate(), 5);
        compare(Logic.parseDate("2026-12-05").getMonth(), 11);
        compare(Logic.parseDate("bad"), null);
    }

    function test_age() {
        compare(Logic.age(0, 90 * 60000), { value: 90, unit: "min" });
        compare(Logic.age(0, 5 * 3600000), { value: 5, unit: "h" });
        compare(Logic.age(1000, 0), { value: 0, unit: "min" });
    }
}
